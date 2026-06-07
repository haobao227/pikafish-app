# App Game Record Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the App-side game record system for copying, pasting, saving, opening, browsing, annotating, and branching Xiangqi game records without touching the service-side CBF upload pipeline.

**Architecture:** Add a focused `features/game_record` module that owns PFC data, record trees, local storage, clipboard codecs, and navigation state. The existing board and analysis screens will call this module instead of directly managing the current linear `_history` list. Phase 1 keeps all game records local to the App and only reads/writes `.pfc` or clipboard text.

**Tech Stack:** Flutter, Dart, `ChangeNotifier`, existing board domain models, existing `MoveRules`, existing `FenCodec`, existing `chinese_move_notation`, `Clipboard` from Flutter services, and file-backed storage via `path_provider`.

---

## Phase Boundary

This plan implements only App-side functionality:

- `局面 & 棋谱 >` second-level menu.
- Copy current position to the system clipboard as full FEN.
- Copy current mainline game to the system clipboard as Chinese PGN-style text.
- Paste FEN, PFC JSON, or App-generated Chinese game text from the system clipboard.
- Save current record to `已保存(Saved)`.
- Auto-save non-empty current record to `历史记录(History)` when the user clicks `重新开始`.
- Keep at most 50 history records.
- Open, rename, and delete local records.
- Replace the current navigation tab with a game-record navigation view.
- Record manual moves, engine moves, quick moves, and variation moves into a branching game tree.
- Store and edit comments on record nodes.

This plan does not implement:

- Service-side `.cbf` upload or conversion.
- Subscription download APIs.
- Web admin UI.
- Cloud sync.
- Sharing or external storage export.

## Existing Context

Important current files:

- `apps/mobile/lib/app/pikafish_app.dart`
  - Owns `_position`, `_history`, `_historyIndex`, toolbar actions, move application, reset, analysis restart, and board arrows.
  - This file is already large. The plan moves game-record state into a controller and leaves the screen mostly as orchestration.
- `apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart`
  - Contains the top toolbar and menu.
  - `局面 & 棋谱` and copy/save/open items are currently disabled flat items.
- `apps/mobile/lib/features/analysis/presentation/analysis_panel.dart`
  - Owns the bottom tabs.
  - Current `导航` tab displays only engine PV from `NavigationView`.
- `apps/mobile/lib/features/analysis/presentation/navigation_view.dart`
  - Current engine PV navigation view. Phase 1 will replace this with game-record navigation UI.
- `apps/mobile/lib/features/analysis/data/chinese_move_notation.dart`
  - Already converts FEN + PV UCI moves to Chinese moves.
  - Needs a public single-move conversion API for record nodes and reverse text parsing.
- `apps/mobile/lib/features/board/domain/fen_codec.dart`
  - Currently parses and writes only 2-field FEN: `<board> <side>`.
  - Needs to accept 6-field FEN and write full clipboard FEN.
- `apps/mobile/lib/features/board/domain/move_rules.dart`
  - Used for legal move checks.
  - The Chinese game text parser can enumerate legal moves through this.
- `apps/mobile/lib/core/storage/local_store.dart`
  - Currently wraps `SharedPreferences` for settings and saved FEN lists.
  - Phase 1 game records should use file-backed storage, not `SharedPreferences`, because comments and branches can grow.

## New File Structure

Create:

```text
apps/mobile/lib/features/game_record/
  application/
    game_record_controller.dart
    game_record_state.dart
  data/
    clipboard_record_codec.dart
    game_record_repository.dart
    pfc_codec.dart
  domain/
    game_node.dart
    game_record.dart
    game_record_tree.dart
    record_collection.dart
  presentation/
    game_record_library_screen.dart
    game_record_navigation_view.dart
    record_operation_sheet.dart

apps/mobile/test/game_record/
  clipboard_record_codec_test.dart
  game_record_controller_test.dart
  game_record_navigation_view_test.dart
  game_record_repository_test.dart
  game_record_tree_test.dart
  pfc_codec_test.dart
```

Modify:

```text
apps/mobile/pubspec.yaml
apps/mobile/lib/app/pikafish_app.dart
apps/mobile/lib/features/analysis/data/chinese_move_notation.dart
apps/mobile/lib/features/analysis/presentation/analysis_panel.dart
apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart
apps/mobile/lib/features/analysis/presentation/navigation_view.dart
apps/mobile/lib/features/board/domain/fen_codec.dart
apps/mobile/test/analysis/chinese_move_notation_test.dart
apps/mobile/test/analysis/analysis_panel_test.dart
apps/mobile/test/board/fen_codec_test.dart
```

Delete no files in Phase 1. Existing `positions` remains untouched for now.

---

### Task 1: FEN and Single-Move Notation Foundation

**Files:**

- Modify: `apps/mobile/lib/features/board/domain/fen_codec.dart`
- Modify: `apps/mobile/lib/features/analysis/data/chinese_move_notation.dart`
- Test: `apps/mobile/test/board/fen_codec_test.dart`
- Test: `apps/mobile/test/analysis/chinese_move_notation_test.dart`

- [ ] **Step 1: Add failing FEN tests**

Append these tests to `apps/mobile/test/board/fen_codec_test.dart` inside `group('FenCodec', ...)`:

```dart
test('parses full six-field FEN while preserving board and side', () {
  final position = FenCodec.parse(
    'rnbakabr1/9/1c4nc1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C1N2/9/RNBAKAB1R w - - 4 3',
  );

  expect(position.sideToMove, SideToMove.red);
  expect(position.pieceAt(0, 0)?.code, 'br');
  expect(position.pieceAt(7, 2)?.code, 'bn');
  expect(FenCodec.write(position), contains(' w'));
});

test('writes full clipboard FEN with default counters', () {
  final position = FenCodec.parse(startingFen);

  expect(
    FenCodec.writeFull(position),
    '$startingFen - - 0 1',
  );
});
```

- [ ] **Step 2: Run FEN tests and verify they fail**

Run:

```powershell
flutter test test/board/fen_codec_test.dart
```

Expected before implementation: `parses full six-field FEN` fails because current `FenCodec.parse` requires exactly 2 fields, and `writeFull` is undefined.

- [ ] **Step 3: Implement FEN compatibility**

Update `FenCodec.parse` and add `writeFull`:

```dart
static PositionState parse(String fen) {
  final fields = fen.trim().split(RegExp(r'\s+'));
  if (fields.length != 2 && fields.length != 6) {
    throw const FormatException(
      'FEN must contain 2 or 6 fields',
    );
  }
  // Existing board and side parsing stays the same and reads fields[0]/fields[1].
}

static String writeFull(
  PositionState position, {
  int halfmoveClock = 0,
  int fullmoveNumber = 1,
}) {
  return '${write(position)} - - $halfmoveClock $fullmoveNumber';
}
```

Keep `write(position)` returning the current 2-field App FEN so existing engine calls do not change.

- [ ] **Step 4: Add failing single-move notation tests**

Append to `apps/mobile/test/analysis/chinese_move_notation_test.dart`:

```dart
test('converts one UCI move and returns the resulting position', () {
  final position = FenCodec.parse(startFen);

  final converted = uciMoveToChinese(position, 'h2e2');

  expect(converted.notation, '炮二平五');
  expect(converted.move.toString(), 'h2e2');
  expect(converted.position.sideToMove, SideToMove.black);
  expect(converted.position.pieceAt(4, 7)?.code, 'rc');
});
```

Add imports:

```dart
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';
```

- [ ] **Step 5: Run notation tests and verify they fail**

Run:

```powershell
flutter test test/analysis/chinese_move_notation_test.dart
```

Expected before implementation: `uciMoveToChinese` is undefined.

- [ ] **Step 6: Expose the single-move conversion API**

In `apps/mobile/lib/features/analysis/data/chinese_move_notation.dart`, make the converted type public:

```dart
class ChineseConvertedMove {
  const ChineseConvertedMove({
    required this.notation,
    required this.move,
    required this.position,
  });

  final String notation;
  final UciMove move;
  final PositionState position;
}
```

Add:

```dart
ChineseConvertedMove uciMoveToChinese(PositionState position, String moveText) {
  final converted = _moveToChinese(position, moveText);
  if (converted == null) {
    throw FormatException('Cannot convert UCI move to Chinese notation: $moveText');
  }
  return converted;
}
```

Change `_moveToChinese` to return `ChineseConvertedMove?` and include `move`.

- [ ] **Step 7: Run focused tests**

Run:

```powershell
flutter test test/board/fen_codec_test.dart test/analysis/chinese_move_notation_test.dart
```

Expected: all tests pass.

- [ ] **Step 8: Commit**

```powershell
git add apps/mobile/lib/features/board/domain/fen_codec.dart apps/mobile/lib/features/analysis/data/chinese_move_notation.dart apps/mobile/test/board/fen_codec_test.dart apps/mobile/test/analysis/chinese_move_notation_test.dart
git commit -m "Add record-friendly FEN and notation helpers"
```

---

### Task 2: Game Record Domain Tree

**Files:**

- Create: `apps/mobile/lib/features/game_record/domain/game_node.dart`
- Create: `apps/mobile/lib/features/game_record/domain/game_record.dart`
- Create: `apps/mobile/lib/features/game_record/domain/game_record_tree.dart`
- Test: `apps/mobile/test/game_record/game_record_tree_test.dart`

- [ ] **Step 1: Write failing tree tests**

Create `apps/mobile/test/game_record/game_record_tree_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  group('GameRecordTree', () {
    test('creates a root node from an initial position', () {
      final tree = GameRecordTree.initial(FenCodec.parse(startFen));

      expect(tree.currentNode.id, 'root');
      expect(tree.currentPosition.sideToMove.name, 'red');
      expect(tree.canGoPrevious, isFalse);
      expect(tree.canGoNext, isFalse);
      expect(tree.isEmpty, isTrue);
    });

    test('adds mainline moves and navigates backward and forward', () {
      var tree = GameRecordTree.initial(FenCodec.parse(startFen));

      tree = tree.addMove('h2e2');
      tree = tree.addMove('h9g7');

      expect(tree.currentNode.moveText, '马8进7');
      expect(tree.canGoPrevious, isTrue);
      expect(tree.canGoNext, isFalse);

      final previous = tree.goPrevious();
      expect(previous.currentNode.moveText, '炮二平五');
      expect(previous.canGoNext, isTrue);

      final next = previous.goNext();
      expect(next.currentNode.moveText, '马8进7');
    });

    test('creates a variation after moving back', () {
      var tree = GameRecordTree.initial(FenCodec.parse(startFen));
      tree = tree.addMove('h2e2');
      tree = tree.addMove('h9g7');
      tree = tree.goPrevious();
      tree = tree.addMove('b9c7');

      final rootChild = tree.nodeById('root').children.single;
      final firstMove = tree.nodeById(rootChild);

      expect(firstMove.children, hasLength(2));
      expect(firstMove.mainChildId, isNotNull);
      expect(tree.currentNode.moveText, '马2进3');
    });

    test('reuses an existing child when the same variation is played again', () {
      var tree = GameRecordTree.initial(FenCodec.parse(startFen));
      tree = tree.addMove('h2e2');
      tree = tree.addMove('h9g7');
      tree = tree.goPrevious().addMove('b9c7');
      final currentId = tree.currentNode.id;

      tree = tree.goPrevious().addMove('b9c7');

      expect(tree.currentNode.id, currentId);
    });
  });
}
```

- [ ] **Step 2: Run tree tests and verify they fail**

Run:

```powershell
flutter test test/game_record/game_record_tree_test.dart
```

Expected before implementation: missing files.

- [ ] **Step 3: Create `GameNode`**

Create `apps/mobile/lib/features/game_record/domain/game_node.dart`:

```dart
import '../../board/domain/uci_move.dart';

class GameNode {
  const GameNode({
    required this.id,
    required this.parentId,
    required this.ply,
    required this.beforeFen,
    required this.afterFen,
    required this.moveUci,
    required this.moveText,
    required this.comment,
    required this.children,
    required this.mainChildId,
  });

  final String id;
  final String? parentId;
  final int ply;
  final String? beforeFen;
  final String afterFen;
  final String? moveUci;
  final String moveText;
  final String comment;
  final List<String> children;
  final String? mainChildId;

  UciMove? get parsedMove {
    final value = moveUci;
    if (value == null) {
      return null;
    }
    return UciMove.parse(value);
  }

  GameNode copyWith({
    String? comment,
    List<String>? children,
    String? mainChildId,
  }) {
    return GameNode(
      id: id,
      parentId: parentId,
      ply: ply,
      beforeFen: beforeFen,
      afterFen: afterFen,
      moveUci: moveUci,
      moveText: moveText,
      comment: comment ?? this.comment,
      children: children ?? this.children,
      mainChildId: mainChildId ?? this.mainChildId,
    );
  }
}
```

- [ ] **Step 4: Create `GameRecord`**

Create `apps/mobile/lib/features/game_record/domain/game_record.dart`:

```dart
import 'game_node.dart';

class GameRecord {
  const GameRecord({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.initialFen,
    required this.rootNodeId,
    required this.currentNodeId,
    required this.nodes,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String initialFen;
  final String rootNodeId;
  final String currentNodeId;
  final Map<String, GameNode> nodes;
}
```

- [ ] **Step 5: Create `GameRecordTree`**

Create `apps/mobile/lib/features/game_record/domain/game_record_tree.dart` with immutable methods:

```dart
class GameRecordTree {
  GameRecordTree(this.record);

  factory GameRecordTree.initial(PositionState position) {
    final fen = FenCodec.write(position);
    final now = DateTime.now();
    final root = GameNode(
      id: 'root',
      parentId: null,
      ply: 0,
      beforeFen: null,
      afterFen: fen,
      moveUci: null,
      moveText: '开始',
      comment: '',
      children: const [],
      mainChildId: null,
    );
    return GameRecordTree(
      GameRecord(
        id: _newRecordId(),
        title: _defaultRecordTitle(now),
        createdAt: now,
        updatedAt: now,
        initialFen: fen,
        rootNodeId: 'root',
        currentNodeId: 'root',
        nodes: {'root': root},
      ),
    );
  }

  final GameRecord record;

  GameNode get currentNode => nodeById(record.currentNodeId);
  PositionState get currentPosition => FenCodec.parse(currentNode.afterFen);
  bool get isEmpty => nodeById(record.rootNodeId).children.isEmpty;
  bool get canGoPrevious => currentNode.parentId != null;
  bool get canGoNext => currentNode.mainChildId != null;

  GameNode nodeById(String id) {
    final node = record.nodes[id];
    if (node == null) {
      throw StateError('Missing game node: $id');
    }
    return node;
  }
}
```

Then implement `addMove`, `goPrevious`, `goNext`, `goToNode`, and `updateComment`. Use `uciMoveToChinese(currentPosition, uci)` to generate `moveText`, after position, and after FEN.

Use node IDs like `n${record.nodes.length}`. This is deterministic enough for local records and tests.

- [ ] **Step 6: Run tree tests**

Run:

```powershell
flutter test test/game_record/game_record_tree_test.dart
```

Expected: all tests pass.

- [ ] **Step 7: Commit**

```powershell
git add apps/mobile/lib/features/game_record/domain apps/mobile/test/game_record/game_record_tree_test.dart
git commit -m "Add game record tree domain"
```

---

### Task 3: PFC Codec

**Files:**

- Create: `apps/mobile/lib/features/game_record/data/pfc_codec.dart`
- Test: `apps/mobile/test/game_record/pfc_codec_test.dart`

- [ ] **Step 1: Write failing PFC codec tests**

Create `apps/mobile/test/game_record/pfc_codec_test.dart`:

```dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/data/pfc_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  test('encodes and decodes a branching PFC record', () {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7');
    tree = tree.updateComment('测试注释');

    final encoded = PfcCodec.encode(tree.record);
    final decoded = PfcCodec.decode(encoded);

    expect(decoded.currentNodeId, tree.record.currentNodeId);
    expect(decoded.nodes, hasLength(tree.record.nodes.length));
    expect(decoded.nodes[decoded.currentNodeId]!.comment, '测试注释');
    expect(jsonDecode(encoded)['format'], 'pikafish.pfc');
    expect(jsonDecode(encoded)['pfcVersion'], 1);
  });

  test('rejects non-PFC json', () {
    expect(
      () => PfcCodec.decode('{"format":"other"}'),
      throwsFormatException,
    );
  });
}
```

- [ ] **Step 2: Run tests and verify they fail**

Run:

```powershell
flutter test test/game_record/pfc_codec_test.dart
```

Expected before implementation: missing codec file.

- [ ] **Step 3: Implement `PfcCodec`**

Create `apps/mobile/lib/features/game_record/data/pfc_codec.dart`:

```dart
import 'dart:convert';

import '../domain/game_node.dart';
import '../domain/game_record.dart';

class PfcCodec {
  const PfcCodec._();

  static const format = 'pikafish.pfc';
  static const version = 1;

  static String encode(GameRecord record) {
    return jsonEncode({
      'format': format,
      'pfcVersion': version,
      'type': 'xiangqi_game',
      'id': record.id,
      'title': record.title,
      'createdAt': record.createdAt.toIso8601String(),
      'updatedAt': record.updatedAt.toIso8601String(),
      'initialFen': record.initialFen,
      'rootNodeId': record.rootNodeId,
      'currentNodeId': record.currentNodeId,
      'nodes': record.nodes.values.map(_nodeToJson).toList(growable: false),
    });
  }
}
```

Add `_nodeToJson`, `decode`, `_nodeFromJson`, and strict validation:

- `format` must equal `pikafish.pfc`.
- `pfcVersion` must equal `1`.
- `nodes` must be a list.
- each node must contain `id`, `ply`, `afterFen`, `moveText`, `children`.

- [ ] **Step 4: Run codec tests**

Run:

```powershell
flutter test test/game_record/pfc_codec_test.dart
```

Expected: all tests pass.

- [ ] **Step 5: Commit**

```powershell
git add apps/mobile/lib/features/game_record/data/pfc_codec.dart apps/mobile/test/game_record/pfc_codec_test.dart
git commit -m "Add PFC codec"
```

---

### Task 4: Clipboard Record Codec

**Files:**

- Create: `apps/mobile/lib/features/game_record/data/clipboard_record_codec.dart`
- Test: `apps/mobile/test/game_record/clipboard_record_codec_test.dart`

- [ ] **Step 1: Write failing clipboard codec tests**

Create `apps/mobile/test/game_record/clipboard_record_codec_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/data/clipboard_record_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  test('copies position as full FEN', () {
    final position = FenCodec.parse(startFen);

    expect(
      ClipboardRecordCodec.copyPositionText(position),
      '$startFen - - 0 1',
    );
  });

  test('copies mainline game without branches or comments', () {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7').updateComment('不会复制');

    final text = ClipboardRecordCodec.copyGameText(tree.record);

    expect(text, contains('[FEN "$startFen - - 0 1"]'));
    expect(text, contains('1. 炮二平五'));
    expect(text, contains('马8进7'));
    expect(text, isNot(contains('马2进3')));
    expect(text, isNot(contains('不会复制')));
    expect(text.trimRight().endsWith('*'), isTrue);
  });

  test('pastes FEN as a new root-only record', () {
    final result = ClipboardRecordCodec.parsePasteText('$startFen - - 0 1');

    expect(result.record.currentNodeId, 'root');
    expect(result.record.initialFen, startFen);
  });
}
```

- [ ] **Step 2: Run tests and verify they fail**

Run:

```powershell
flutter test test/game_record/clipboard_record_codec_test.dart
```

Expected before implementation: missing codec file.

- [ ] **Step 3: Implement copy helpers**

Create `apps/mobile/lib/features/game_record/data/clipboard_record_codec.dart`:

```dart
class ClipboardRecordCodec {
  const ClipboardRecordCodec._();

  static String copyPositionText(PositionState position) {
    return FenCodec.writeFull(position);
  }

  static String copyGameText(GameRecord record) {
    final lines = <String>['[FEN "${_fullFen(record.initialFen)}"]'];
    final mainline = _mainline(record);
    for (var index = 0; index < mainline.length; index += 2) {
      final moveNumber = index ~/ 2 + 1;
      lines.add(' $moveNumber. ${mainline[index].moveText}');
      if (index + 1 < mainline.length) {
        lines.add('    ${mainline[index + 1].moveText}');
      }
    }
    lines.add(' *');
    return lines.join('\n');
  }
}
```

Use `mainChildId` from root to follow only the mainline. Do not include branches or comments.

- [ ] **Step 4: Implement paste parsing for PFC and FEN**

Add:

```dart
class ClipboardPasteResult {
  const ClipboardPasteResult({required this.record});

  final GameRecord record;
}
```

Implement `parsePasteText`:

1. Trim input.
2. If it starts with `{`, try `PfcCodec.decode`.
3. Otherwise try `FenCodec.parse`.
4. Return `GameRecordTree.initial(position).record`.

- [ ] **Step 5: Add App-generated Chinese game text parse tests**

Append:

```dart
test('pastes App-generated Chinese mainline game text', () {
  final text = '''
[FEN "$startFen - - 0 1"]
 1. 炮二平五
    马8进7
 2. 马二进三
 *
''';

  final result = ClipboardRecordCodec.parsePasteText(text);
  final tree = GameRecordTree(result.record);

  expect(tree.currentNode.moveText, '马二进三');
  expect(result.record.nodes, hasLength(4));
});
```

- [ ] **Step 6: Implement Chinese game text parsing**

For App-generated text:

1. Extract `[FEN "..."]`.
2. Strip move numbers like `1.`.
3. Strip trailing `*`.
4. Split remaining non-empty move tokens.
5. Starting from the FEN position, enumerate legal UCI moves for each token:

```dart
Iterable<String> _legalUciMoves(PositionState position) sync* {
  for (var fromRank = 0; fromRank < BoardSquare.rankCount; fromRank += 1) {
    for (var fromFile = 0; fromFile < BoardSquare.fileCount; fromFile += 1) {
      final from = BoardSquare(fromFile, fromRank);
      final piece = position.pieceAt(fromFile, fromRank);
      if (piece == null) {
        continue;
      }
      for (var toRank = 0; toRank < BoardSquare.rankCount; toRank += 1) {
        for (var toFile = 0; toFile < BoardSquare.fileCount; toFile += 1) {
          final to = BoardSquare(toFile, toRank);
          if (MoveRules.isLegalMove(position, from, to)) {
            yield UciMove(from: from, to: to).toString();
          }
        }
      }
    }
  }
}
```

Match a Chinese token by converting each legal UCI candidate with `uciMoveToChinese`. If zero or more than one candidate matches, throw `FormatException` with the token text.

- [ ] **Step 7: Run clipboard tests**

Run:

```powershell
flutter test test/game_record/clipboard_record_codec_test.dart
```

Expected: all tests pass.

- [ ] **Step 8: Commit**

```powershell
git add apps/mobile/lib/features/game_record/data/clipboard_record_codec.dart apps/mobile/test/game_record/clipboard_record_codec_test.dart
git commit -m "Add game record clipboard codecs"
```

---

### Task 5: File-Backed Local Record Repository

**Files:**

- Modify: `apps/mobile/pubspec.yaml`
- Create: `apps/mobile/lib/features/game_record/domain/record_collection.dart`
- Create: `apps/mobile/lib/features/game_record/data/game_record_repository.dart`
- Test: `apps/mobile/test/game_record/game_record_repository_test.dart`

- [ ] **Step 1: Add dependency**

Run:

```powershell
flutter pub add path_provider
```

Expected: `pubspec.yaml` and `pubspec.lock` update.

- [ ] **Step 2: Write failing repository tests**

Create `apps/mobile/test/game_record/game_record_repository_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pfc_records_');
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('saves and loads a saved record', () async {
    final repository = GameRecordRepository(root);
    final record = GameRecordTree.initial(FenCodec.parse(startFen))
        .addMove('h2e2')
        .record;

    await repository.saveSaved(record);

    final records = await repository.loadSaved();
    expect(records, hasLength(1));
    expect(records.single.id, record.id);
  });

  test('keeps only the newest 50 history records', () async {
    final repository = GameRecordRepository(root);

    for (var index = 0; index < 55; index += 1) {
      final record = GameRecordTree.initial(FenCodec.parse(startFen))
          .addMove('h2e2')
          .rename('对战 $index')
          .record;
      await repository.saveHistory(record);
    }

    final history = await repository.loadHistory();
    expect(history, hasLength(50));
    expect(history.first.title, '对战 54');
    expect(history.last.title, '对战 5');
  });

  test('renames and deletes records inside one collection', () async {
    final repository = GameRecordRepository(root);
    final record = GameRecordTree.initial(FenCodec.parse(startFen))
        .addMove('h2e2')
        .record;

    await repository.saveSaved(record);
    await repository.rename(collection: RecordCollection.saved, id: record.id, title: '新名字');

    expect((await repository.loadSaved()).single.title, '新名字');

    await repository.delete(collection: RecordCollection.saved, id: record.id);

    expect(await repository.loadSaved(), isEmpty);
  });
}
```

- [ ] **Step 3: Run repository tests and verify they fail**

Run:

```powershell
flutter test test/game_record/game_record_repository_test.dart
```

Expected before implementation: missing repository files and `rename` method on tree.

- [ ] **Step 4: Add `RecordCollection`**

Create `apps/mobile/lib/features/game_record/domain/record_collection.dart`:

```dart
enum RecordCollection {
  saved,
  history;

  String get directoryName {
    return switch (this) {
      RecordCollection.saved => 'saved',
      RecordCollection.history => 'history',
    };
  }
}
```

- [ ] **Step 5: Add tree rename support**

In `GameRecordTree`, add:

```dart
GameRecordTree rename(String title) {
  return GameRecordTree(
    record.copyWith(title: title, updatedAt: DateTime.now()),
  );
}
```

Add `copyWith` to `GameRecord`.

- [ ] **Step 6: Implement repository**

Create `apps/mobile/lib/features/game_record/data/game_record_repository.dart`:

```dart
class GameRecordRepository {
  GameRecordRepository(this.rootDirectory);

  static const maxHistoryRecords = 50;

  final Directory rootDirectory;

  Future<List<GameRecord>> loadSaved() {
    return _loadCollection(RecordCollection.saved);
  }

  Future<List<GameRecord>> loadHistory() {
    return _loadCollection(RecordCollection.history);
  }

  Future<void> saveSaved(GameRecord record) {
    return _saveRecord(RecordCollection.saved, record);
  }

  Future<void> saveHistory(GameRecord record) async {
    await _saveRecord(RecordCollection.history, record);
    await _trimHistory();
  }
}
```

Store each record as:

```text
<root>/records/saved/<id>.pfc
<root>/records/history/<id>.pfc
```

Load newest first by `updatedAt`, descending. Rename should decode, update title and `updatedAt`, and rewrite. Delete should remove the file if it exists.

- [ ] **Step 7: Add production directory helper**

In the same file add:

```dart
Future<Directory> defaultGameRecordRootDirectory() async {
  final documents = await getApplicationDocumentsDirectory();
  return Directory('${documents.path}${Platform.pathSeparator}records');
}
```

- [ ] **Step 8: Run repository tests**

Run:

```powershell
flutter test test/game_record/game_record_repository_test.dart
```

Expected: all tests pass.

- [ ] **Step 9: Commit**

```powershell
git add apps/mobile/pubspec.yaml apps/mobile/pubspec.lock apps/mobile/lib/features/game_record/domain apps/mobile/lib/features/game_record/data/game_record_repository.dart apps/mobile/test/game_record/game_record_repository_test.dart
git commit -m "Add local game record repository"
```

---

### Task 6: Game Record Controller

**Files:**

- Create: `apps/mobile/lib/features/game_record/application/game_record_state.dart`
- Create: `apps/mobile/lib/features/game_record/application/game_record_controller.dart`
- Test: `apps/mobile/test/game_record/game_record_controller_test.dart`

- [ ] **Step 1: Write failing controller tests**

Create `apps/mobile/test/game_record/game_record_controller_test.dart` with a fake repository backed by temp directories:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_controller.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/record_collection.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late Directory root;
  late GameRecordController controller;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pfc_controller_');
    controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse(startFen),
    );
    await controller.load();
  });

  tearDown(() async {
    controller.dispose();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('records moves and exposes navigation flags', () {
    controller.recordMove('h2e2');

    expect(controller.state.currentNode.moveText, '炮二平五');
    expect(controller.state.canGoPrevious, isTrue);
    expect(controller.state.canGoNext, isFalse);

    controller.goPrevious();
    expect(controller.state.canGoNext, isTrue);
  });

  test('saves current record into saved records', () async {
    controller.recordMove('h2e2');

    await controller.saveCurrent();

    expect(controller.state.savedRecords, hasLength(1));
    expect(controller.state.savedRecords.single.title, controller.state.tree.record.title);
  });

  test('reset saves non-empty record to history and clears board', () async {
    controller.recordMove('h2e2');

    await controller.resetTo(FenCodec.parse(startFen));

    expect(controller.state.historyRecords, hasLength(1));
    expect(controller.state.tree.isEmpty, isTrue);
  });

  test('rename history record does not move it into saved records', () async {
    controller.recordMove('h2e2');
    await controller.resetTo(FenCodec.parse(startFen));
    final id = controller.state.historyRecords.single.id;

    await controller.renameRecord(
      collection: RecordCollection.history,
      id: id,
      title: '重命名历史',
    );

    expect(controller.state.savedRecords, isEmpty);
    expect(controller.state.historyRecords.single.title, '重命名历史');
  });
}
```

- [ ] **Step 2: Run tests and verify they fail**

Run:

```powershell
flutter test test/game_record/game_record_controller_test.dart
```

Expected before implementation: missing controller files.

- [ ] **Step 3: Create `GameRecordState`**

Create `apps/mobile/lib/features/game_record/application/game_record_state.dart`:

```dart
class GameRecordState {
  const GameRecordState({
    required this.tree,
    required this.savedRecords,
    required this.historyRecords,
    this.errorText,
  });

  final GameRecordTree tree;
  final List<GameRecord> savedRecords;
  final List<GameRecord> historyRecords;
  final String? errorText;

  PositionState get currentPosition => tree.currentPosition;
  GameNode get currentNode => tree.currentNode;
  bool get canGoPrevious => tree.canGoPrevious;
  bool get canGoNext => tree.canGoNext;
}
```

- [ ] **Step 4: Create `GameRecordController`**

Create `apps/mobile/lib/features/game_record/application/game_record_controller.dart`:

```dart
class GameRecordController extends ChangeNotifier {
  GameRecordController({
    required GameRecordRepository repository,
    required PositionState initialPosition,
  }) : _repository = repository,
       _state = GameRecordState(
         tree: GameRecordTree.initial(initialPosition),
         savedRecords: const [],
         historyRecords: const [],
       );

  final GameRecordRepository _repository;
  GameRecordState _state;

  GameRecordState get state => _state;

  Future<void> load() async {
    await _reloadCollections();
    notifyListeners();
  }
}
```

Add methods:

- `recordMove(String uci)`
- `goPrevious()`
- `goNext()`
- `goToNode(String nodeId)`
- `updateComment(String comment)`
- `replaceCurrent(GameRecord record)`
- `resetTo(PositionState position)`
- `saveCurrent()`
- `renameRecord({required RecordCollection collection, required String id, required String title})`
- `deleteRecord({required RecordCollection collection, required String id})`
- `loadRecord({required RecordCollection collection, required String id})`

Use repository reload after save/rename/delete.

- [ ] **Step 5: Run controller tests**

Run:

```powershell
flutter test test/game_record/game_record_controller_test.dart
```

Expected: all tests pass.

- [ ] **Step 6: Commit**

```powershell
git add apps/mobile/lib/features/game_record/application apps/mobile/test/game_record/game_record_controller_test.dart
git commit -m "Add game record controller"
```

---

### Task 7: Record Library Screen

**Files:**

- Create: `apps/mobile/lib/features/game_record/presentation/game_record_library_screen.dart`
- Create: `apps/mobile/lib/features/game_record/presentation/record_operation_sheet.dart`
- Test: `apps/mobile/test/game_record/game_record_library_screen_test.dart`

- [ ] **Step 1: Write failing screen tests**

Create `apps/mobile/test/game_record/game_record_library_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/record_collection.dart';
import 'package:pikafish_mobile/features/game_record/presentation/game_record_library_screen.dart';

void main() {
  testWidgets('shows saved and history records and emits open action', (tester) async {
    final opened = <String>[];
    final record = _record(id: 'r1', title: '对战 2026-06-06 22.20.10');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (collection, id) => opened.add('${collection.name}:$id'),
          onRename: (_, __, ___) async {},
          onDelete: (_, __) async {},
        ),
      ),
    );

    expect(find.text('已保存(Saved)'), findsOneWidget);
    expect(find.text('对战 2026-06-06 22.20.10.pfc'), findsOneWidget);

    await tester.tap(find.text('对战 2026-06-06 22.20.10.pfc'));
    expect(opened, ['saved:r1']);
  });
}
```

Implement `_record` test helper in the test file using a minimal `GameRecord`.

- [ ] **Step 2: Run screen tests and verify they fail**

Run:

```powershell
flutter test test/game_record/game_record_library_screen_test.dart
```

Expected before implementation: missing screen file.

- [ ] **Step 3: Implement `GameRecordLibraryScreen`**

UI requirements:

- Top row: back button and title `打开棋谱`.
- Dropdown or segmented control for `已保存(Saved)` and `历史记录(History)`.
- List rows:

```text
对战 2026-06-06 22.24.50.pfc        操作>
```

- Row tap calls `onOpen(collection, record.id)`.
- `操作>` opens operation sheet.

- [ ] **Step 4: Implement operation sheet**

`record_operation_sheet.dart` exposes:

```dart
Future<RecordOperation?> showRecordOperationSheet(BuildContext context)
```

`RecordOperation` values:

```dart
enum RecordOperation { rename, delete }
```

The sheet shows only:

```text
重命名
删除
```

- [ ] **Step 5: Add rename/delete widget tests**

Extend the screen test:

```dart
testWidgets('operation menu supports rename and delete', (tester) async {
  final calls = <String>[];
  final record = _record(id: 'r1', title: '旧名字');

  await tester.pumpWidget(
    MaterialApp(
      home: GameRecordLibraryScreen(
        savedRecords: [record],
        historyRecords: const [],
        onOpen: (_, __) {},
        onRename: (collection, id, title) async => calls.add('rename:${collection.name}:$id:$title'),
        onDelete: (collection, id) async => calls.add('delete:${collection.name}:$id'),
      ),
    ),
  );

  await tester.tap(find.text('操作>'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('删除'));
  await tester.pumpAndSettle();

  expect(calls, ['delete:saved:r1']);
});
```

- [ ] **Step 6: Run screen tests**

Run:

```powershell
flutter test test/game_record/game_record_library_screen_test.dart
```

Expected: all tests pass.

- [ ] **Step 7: Commit**

```powershell
git add apps/mobile/lib/features/game_record/presentation/game_record_library_screen.dart apps/mobile/lib/features/game_record/presentation/record_operation_sheet.dart apps/mobile/test/game_record/game_record_library_screen_test.dart
git commit -m "Add game record library screen"
```

---

### Task 8: Game Record Navigation View

**Files:**

- Create: `apps/mobile/lib/features/game_record/presentation/game_record_navigation_view.dart`
- Modify: `apps/mobile/lib/features/analysis/presentation/analysis_panel.dart`
- Modify: `apps/mobile/lib/features/analysis/presentation/navigation_view.dart`
- Test: `apps/mobile/test/game_record/game_record_navigation_view_test.dart`
- Test: `apps/mobile/test/analysis/analysis_panel_test.dart`

- [ ] **Step 1: Write failing navigation view tests**

Create `apps/mobile/test/game_record/game_record_navigation_view_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
import 'package:pikafish_mobile/features/game_record/presentation/game_record_navigation_view.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  testWidgets('shows mainline, current highlight, branches, and comment box', (tester) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7');

    final selectedBranches = <String>[];
    final comments = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            onSelectNode: (_) {},
            onSelectBranch: selectedBranches.add,
            onCommentChanged: comments.add,
          ),
        ),
      ),
    );

    expect(find.text('开始 (0)'), findsOneWidget);
    expect(find.textContaining('炮二平五'), findsOneWidget);
    expect(find.text('分支招法:'), findsOneWidget);
    expect(find.text('马8进7'), findsOneWidget);
    expect(find.text('马2进3'), findsOneWidget);
    expect(find.text('注释(可编辑)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '批注');
    expect(comments.last, '批注');
  });
}
```

- [ ] **Step 2: Run navigation tests and verify they fail**

Run:

```powershell
flutter test test/game_record/game_record_navigation_view_test.dart
```

Expected before implementation: missing view file.

- [ ] **Step 3: Implement navigation view**

`GameRecordNavigationView` layout:

- Left column:
  - `开始 (0)`
  - move list grouped by two plies:

```text
1.  炮二平五 (1)
    马8进7 (2)
2.  马二进三 (3)
```

- Current node highlighted with a light lavender background.
- Right column:
  - `分支招法:`
  - child moves of the current node.
  - Current `mainChildId` highlighted.
- Below right column:
  - `注释(可编辑)`
  - multiline `TextField`.
- Bottom:
  - `播放`, `<<`, `<`, `>`, `>>` buttons can be UI-only in Phase 1 except `<` and `>` are already controlled by toolbar. Do not wire play automation in this phase.

- [ ] **Step 4: Wire analysis panel to accept record navigation**

Modify `AnalysisPanel`:

```dart
class AnalysisPanel extends StatefulWidget {
  const AnalysisPanel({
    super.key,
    required this.state,
    this.recordState,
    this.onRecordNodeSelected,
    this.onRecordBranchSelected,
    this.onRecordCommentChanged,
    this.compact = false,
  });

  final GameRecordState? recordState;
  final ValueChanged<String>? onRecordNodeSelected;
  final ValueChanged<String>? onRecordBranchSelected;
  final ValueChanged<String>? onRecordCommentChanged;
}
```

When tab is `navigation`, show `GameRecordNavigationView` if `recordState != null`; otherwise keep current engine PV `NavigationView`.

- [ ] **Step 5: Update existing analysis panel test**

In `apps/mobile/test/analysis/analysis_panel_test.dart`, keep the existing test expectation for engine PV when no record state is passed. Add one test that passes a record state and expects `开始 (0)` to appear after tapping `导航`.

- [ ] **Step 6: Run UI tests**

Run:

```powershell
flutter test test/game_record/game_record_navigation_view_test.dart test/analysis/analysis_panel_test.dart
```

Expected: all tests pass.

- [ ] **Step 7: Commit**

```powershell
git add apps/mobile/lib/features/game_record/presentation/game_record_navigation_view.dart apps/mobile/lib/features/analysis/presentation/analysis_panel.dart apps/mobile/lib/features/analysis/presentation/navigation_view.dart apps/mobile/test/game_record/game_record_navigation_view_test.dart apps/mobile/test/analysis/analysis_panel_test.dart
git commit -m "Add game record navigation view"
```

---

### Task 9: App Integration, Menu Actions, Clipboard, and Reset History

**Files:**

- Modify: `apps/mobile/lib/main.dart`
- Modify: `apps/mobile/lib/app/pikafish_app.dart`
- Modify: `apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart`
- Test: add focused widget tests to existing app tests or create `apps/mobile/test/game_record/game_record_app_integration_test.dart`

- [ ] **Step 1: Add toolbar actions**

Update `AnalysisToolbarMenuAction`:

```dart
enum AnalysisToolbarMenuAction {
  connectionSettings,
  connectionDiagnostics,
  photoRecognition,
  settingsMenu,
  engineSettings,
  localEngineDiagnostics,
  otherSettings,
  editPosition,
  gameRecordMenu,
  copyPosition,
  copyGame,
  pastePositionOrGame,
  gameRecords,
  openGame,
  saveGame,
  // existing toolbar actions remain
}
```

Replace the disabled `局面 & 棋谱` item and the flat disabled copy/save/open items with a `SubmenuButton`:

```dart
SubmenuButton(
  leadingIcon: const Icon(Icons.description_outlined),
  menuChildren: [
    MenuItemButton(
      leadingIcon: const Icon(Icons.edit_square),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.editPosition),
      child: const Text('编辑局面'),
    ),
    MenuItemButton(
      leadingIcon: const Icon(Icons.copy_outlined),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.copyPosition),
      child: const Text('复制局面'),
    ),
    MenuItemButton(
      leadingIcon: const Icon(Icons.copy_all_outlined),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.copyGame),
      child: const Text('复制棋谱'),
    ),
    MenuItemButton(
      leadingIcon: const Icon(Icons.paste_outlined),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.pastePositionOrGame),
      child: const Text('粘贴 局面/棋谱'),
    ),
    const Divider(height: 1),
    MenuItemButton(
      leadingIcon: const Icon(Icons.history),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.gameRecords),
      child: const Text('对局记录'),
    ),
    MenuItemButton(
      leadingIcon: const Icon(Icons.folder_open_outlined),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.openGame),
      child: const Text('打开棋谱'),
    ),
    MenuItemButton(
      leadingIcon: const Icon(Icons.save_outlined),
      onPressed: () => onSelected(AnalysisToolbarMenuAction.saveGame),
      child: const Text('保存棋谱'),
    ),
  ],
  child: const Text('局面 & 棋谱 >'),
),
```

- [ ] **Step 2: Instantiate `GameRecordController` in `main.dart`**

Modify `main.dart`:

```dart
final recordRoot = await defaultGameRecordRootDirectory();
final gameRecordController = GameRecordController(
  repository: GameRecordRepository(recordRoot),
  initialPosition: FenCodec.parse(startingFenConstant),
);
await gameRecordController.load();

runApp(
  PikafishApp(
    settingsController: settingsController,
    gameRecordController: gameRecordController,
  ),
);
```

Move the starting FEN into a public constant to avoid duplicating it:

```dart
const pikafishStartingFen =
    'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
```

Put this constant in `app/pikafish_app.dart` or a small domain file.

- [ ] **Step 3: Replace `_history` with record controller in `_AnalysisHomeState`**

In `apps/mobile/lib/app/pikafish_app.dart`:

- Add `final GameRecordController? gameRecordController;` to `PikafishApp` and `_AnalysisHome`.
- In state, keep:

```dart
late final GameRecordController _gameRecordController;
```

- In `initState`, use injected controller or create one with an in-memory temporary repository for tests.
- Add listener `_handleGameRecordChanged`.
- Replace:

```dart
late List<PositionState> _history;
var _historyIndex = 0;
```

with:

```dart
PositionState get _position => _gameRecordController.state.currentPosition;
```

If a getter causes too many changes at once, keep `_position` as a mirrored field during Task 9 and remove the mirror in the final cleanup step of the same task.

- [ ] **Step 4: Update move recording**

Replace `_recordPosition(nextPosition, ...)` calls from manual moves and candidate moves with UCI-based recording:

```dart
void _recordMove(
  BoardSquare from,
  BoardSquare to, {
  bool updateAnalysis = true,
}) {
  final uci = UciMove(from: from, to: to).toString();
  _gameRecordController.recordMove(uci);
  _selectedSquare = null;
  _lastMoveFromSquare = from;
  _lastMoveSquare = to;
  _variationCursor = 1;
  _lastEngineMoveFen = null;

  final nextFen = FenCodec.write(_gameRecordController.state.currentPosition);
  if (updateAnalysis && _analysisController.state.enabled) {
    _analysisController.updatePosition(nextFen);
  }
  if (updateAnalysis) {
    unawaited(_ensureEngineAnalysis());
  }
}
```

Position editor results should replace the current record root:

```dart
_gameRecordController.replaceWithPosition(edited);
```

- [ ] **Step 5: Update previous/next navigation**

Replace:

```dart
_goToHistoryIndex(_historyIndex - 1);
```

with:

```dart
_gameRecordController.goPrevious();
_afterRecordPositionChanged();
```

and next similarly:

```dart
_gameRecordController.goNext();
_afterRecordPositionChanged();
```

`_afterRecordPositionChanged` clears selection, updates last move markers from current node, restarts analysis if enabled, and ensures engine play if needed.

- [ ] **Step 6: Implement copy/paste/save/open handlers**

In `_handleToolbarMenuAction`, add:

```dart
case AnalysisToolbarMenuAction.copyPosition:
  await _copyPosition();
  break;
case AnalysisToolbarMenuAction.copyGame:
  await _copyGame();
  break;
case AnalysisToolbarMenuAction.pastePositionOrGame:
  await _pastePositionOrGame();
  break;
case AnalysisToolbarMenuAction.saveGame:
  await _saveCurrentGame();
  break;
case AnalysisToolbarMenuAction.openGame:
case AnalysisToolbarMenuAction.gameRecords:
  await _openGameRecordLibrary();
  break;
```

Handlers:

```dart
Future<void> _copyPosition() async {
  await Clipboard.setData(
    ClipboardData(
      text: ClipboardRecordCodec.copyPositionText(_gameRecordController.state.currentPosition),
    ),
  );
  _showSnackBar('局面已复制');
}

Future<void> _copyGame() async {
  await Clipboard.setData(
    ClipboardData(
      text: ClipboardRecordCodec.copyGameText(_gameRecordController.state.tree.record),
    ),
  );
  _showSnackBar('棋谱已复制');
}
```

Paste flow:

1. Read clipboard text.
2. Show confirm dialog with exact text:

```text
粘贴局面代码将丢失当前局面，确实要粘贴局面代码到当前棋盘吗
```

3. Parse with `ClipboardRecordCodec.parsePasteText`.
4. Replace current record.
5. Stop analysis before replacing.

- [ ] **Step 7: Wire record library screen**

`_openGameRecordLibrary` pushes `GameRecordLibraryScreen` with:

- `savedRecords: _gameRecordController.state.savedRecords`
- `historyRecords: _gameRecordController.state.historyRecords`
- `onOpen`: loads record, pops screen, shows `棋谱已经打开`, switches bottom tab to `导航`
- `onRename`: calls controller rename
- `onDelete`: calls controller delete

To switch the bottom tab, add an optional `initialTab` or controller callback to `AnalysisPanel`. The minimal implementation is to add:

```dart
final AnalysisPanelTab? requestedTab;
```

and make `AnalysisPanelTab` public. If this grows too much, open the record and let the user tap `导航`; then add automatic tab switch in the next task.

- [ ] **Step 8: Reset should save history**

Modify `_resetPosition`:

1. Stop analysis if enabled.
2. Call `_gameRecordController.resetTo(FenCodec.parse(pikafishStartingFen))`.
3. Clear markers and engine state.
4. Do not save empty records.
5. Ensure history is capped by repository.

- [ ] **Step 9: Add integration tests**

Create `apps/mobile/test/game_record/game_record_app_integration_test.dart` with widget tests for:

- menu includes `局面 & 棋谱 >` and active `复制局面`;
- copy position writes Clipboard text;
- save game puts one record into saved list;
- reset after one move puts one record into history.

Use injected temp repository and `GameRecordController`.

- [ ] **Step 10: Run integration tests**

Run:

```powershell
flutter test test/game_record/game_record_app_integration_test.dart
```

Expected: all tests pass.

- [ ] **Step 11: Commit**

```powershell
git add apps/mobile/lib/main.dart apps/mobile/lib/app/pikafish_app.dart apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart apps/mobile/test/game_record/game_record_app_integration_test.dart
git commit -m "Wire game records into app shell"
```

---

### Task 10: Final Verification and Cleanup

**Files:**

- Modify only files touched by prior tasks if cleanup is needed.

- [ ] **Step 1: Run all game record tests**

Run:

```powershell
flutter test test/game_record
```

Expected: all tests pass.

- [ ] **Step 2: Run affected existing tests**

Run:

```powershell
flutter test test/board test/analysis test/storage
```

Expected: all tests pass.

- [ ] **Step 3: Run analyzer**

Run:

```powershell
flutter analyze
```

Expected: no issues.

- [ ] **Step 4: Build debug APK**

Run:

```powershell
flutter build apk --debug
```

Expected: APK build succeeds.

- [ ] **Step 5: Manual emulator smoke test**

Install and run on the Android emulator:

```powershell
flutter run -d emulator-5554
```

Manual acceptance:

1. Open toolbar menu.
2. Open `局面 & 棋谱 >`.
3. Move `炮二平五`.
4. Tap `复制局面`; paste into a text field outside the App and confirm it is full FEN.
5. Tap `复制棋谱`; confirm text contains `[FEN "..."]` and `炮二平五`.
6. Tap `保存棋谱`; open `打开棋谱`; confirm record appears in `已保存(Saved)`.
7. Tap `重新开始`; open `打开棋谱`; confirm old record appears in `历史记录(History)`.
8. Open a record; confirm board restores and `导航` can show the move list.
9. Go back one step and play a different legal move; confirm a branch appears in navigation.
10. Edit the node comment, navigate away, reopen the record, and confirm the comment remains.

- [ ] **Step 6: Inspect for dead code and encoding issues**

Run:

```powershell
rg -n "\x{FFFD}" apps/mobile/lib apps/mobile/test docs
rg -n "Phase 2|temporary marker" apps/mobile/lib/features/game_record apps/mobile/test/game_record
git status --short
```

Expected:

- no replacement characters;
- no temporary markers in the new feature files;
- only intended files changed.

- [ ] **Step 7: Commit final cleanup**

If cleanup changes were needed:

```powershell
git add apps/mobile
git commit -m "Clean up game record phase one"
```

If no cleanup changes were needed, do not create an empty commit.

---

## Implementation Order Summary

1. FEN and single-move Chinese notation helpers.
2. Game record tree domain.
3. PFC codec.
4. Clipboard codec and App-generated Chinese game text parser.
5. File-backed record repository.
6. Game record controller.
7. Record library screen.
8. Record navigation view.
9. App integration with menu, clipboard, save/open/reset/history.
10. Full verification and emulator smoke test.

This order keeps the risky UI integration until after the pure Dart record model is tested.

## Open Risks During Implementation

1. `pikafish_app.dart` is already large. During Task 9, keep edits scoped and move only game-record logic into `GameRecordController`; avoid unrelated refactors.
2. Chinese game text parsing can be ambiguous. The parser must throw `FormatException` when a token matches zero or multiple legal moves.
3. File-backed storage adds `path_provider`; Android build must be checked after dependency installation.
4. `AnalysisPanel` currently owns its selected tab internally. Automatic switching to `导航` after opening a record may require a small public tab API.
5. Current board arrows are used for engine analysis. Branch-preview arrows should be combined with analysis arrows carefully and cleared after the branch is selected or another board action occurs.
