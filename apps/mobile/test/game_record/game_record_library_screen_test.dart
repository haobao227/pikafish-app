import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_node.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/presentation/game_record_library_screen.dart';

void main() {
  testWidgets('shows saved and history records and emits open action', (
    tester,
  ) async {
    final opened = <String>[];
    final record = _record(id: 'r1', title: 'saved-record');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (collection, id) => opened.add('${collection.name}:$id'),
          onRename: (_, _, _) async {},
          onDelete: (_, _) async {},
        ),
      ),
    );

    expect(find.text('saved-record.pfc'), findsOneWidget);

    await tester.tap(find.text('saved-record.pfc'));

    expect(opened, ['saved:r1']);
  });

  testWidgets('operation menu supports delete and refreshes immediately', (
    tester,
  ) async {
    final calls = <String>[];
    final record = _record(id: 'r1', title: 'old-name');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (_, _) {},
          onRename: (collection, id, title) async {
            calls.add('rename:${collection.name}:$id:$title');
          },
          onDelete: (collection, id) async {
            calls.add('delete:${collection.name}:$id');
          },
        ),
      ),
    );

    await _openOperationSheet(tester);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(calls, ['delete:saved:r1']);
    expect(find.text('old-name.pfc'), findsNothing);
  });

  testWidgets('operation menu refreshes renamed record immediately', (
    tester,
  ) async {
    final record = _record(id: 'r1', title: 'old-name');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (_, _) {},
          onRename: (_, _, _) async {},
          onDelete: (_, _) async {},
        ),
      ),
    );

    await _openOperationSheet(tester);
    await tester.tap(find.text('重命名'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'new-name');
    final dialogButtons = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextButton),
    );
    await tester.tap(dialogButtons.last);
    await tester.pumpAndSettle();

    expect(find.text('old-name.pfc'), findsNothing);
    expect(find.text('new-name.pfc'), findsOneWidget);
  });

  testWidgets('operation sheet only exposes rename and delete', (tester) async {
    final record = _record(id: 'r1', title: 'saved-record');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (_, _) {},
          onRename: (_, _, _) async {},
          onDelete: (_, _) async {},
        ),
      ),
    );

    await _openOperationSheet(tester);

    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('分享'), findsNothing);
    expect(find.text('复制到外部存储'), findsNothing);
  });
}

Future<void> _openOperationSheet(WidgetTester tester) async {
  await tester.tap(find.byType(TextButton));
  await tester.pumpAndSettle();
}

GameRecord _record({required String id, required String title}) {
  const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
  final now = DateTime(2026, 6, 6, 22, 20, 10);
  const root = GameNode(
    id: 'root',
    parentId: null,
    ply: 0,
    beforeFen: null,
    afterFen: fen,
    moveUci: null,
    moveText: 'start',
    comment: '',
    children: [],
    mainChildId: null,
  );
  return GameRecord(
    id: id,
    title: title,
    createdAt: now,
    updatedAt: now,
    initialFen: fen,
    rootNodeId: root.id,
    currentNodeId: root.id,
    nodes: const {'root': root},
  );
}
