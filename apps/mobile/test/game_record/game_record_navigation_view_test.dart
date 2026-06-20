import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_node.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
import 'package:pikafish_mobile/features/game_record/presentation/game_record_navigation_view.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  testWidgets('shows mainline, branches, and comment box', (tester) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7');
    final branchParent = tree.branchParentForCurrent();
    final branch = tree.nodeById(branchParent.children.first);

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

    expect(find.text('\u5f00\u59cb (0)'), findsOneWidget);
    expect(find.textContaining(tree.activeLine()[1].moveText), findsWidgets);
    expect(find.text('\u5206\u652f\u62db\u6cd5:'), findsOneWidget);
    expect(find.text('\u6ce8\u91ca(\u53ef\u7f16\u8f91)'), findsOneWidget);

    await tester.tap(find.text(branch.moveText).first);
    expect(selectedBranches, isNotEmpty);

    await tester.enterText(find.byType(TextField), 'note');
    expect(comments.last, 'note');
  });

  testWidgets('keeps future mainline moves visible after moving previous', (
    tester,
  ) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    final futureMoveLabel =
        '${tree.currentNode.moveText} (${tree.currentNode.ply})';
    tree = tree.goPrevious();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text(futureMoveLabel), findsOneWidget);
  });

  testWidgets('hides branch pane when there is only one continuation', (
    tester,
  ) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('\u5206\u652f\u62db\u6cd5:'), findsNothing);
    expect(find.text('\u6682\u65e0\u5206\u652f\u62db\u6cd5'), findsNothing);
    expect(find.text('\u6ce8\u91ca(\u53ef\u7f16\u8f91)'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('record_comment_field'))).height,
      greaterThan(110),
    );
  });

  testWidgets('refreshes comment box when current node changes', (
    tester,
  ) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').updateComment('第一步注释');
    tree = tree.addMove('h9g7').updateComment('第二步注释');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree.goPrevious(),
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
          ),
        ),
      ),
    );
    expect(_commentText(tester), '第一步注释');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
          ),
        ),
      ),
    );

    expect(_commentText(tester), '第二步注释');
  });

  testWidgets('scrolls the mainline list to keep current move visible', (
    tester,
  ) async {
    final tree = _linearTree(currentPly: 24, totalPly: 28);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('第24步 (24)'), findsOneWidget);
  });

  testWidgets('highlights only the active branch row', (tester) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
          ),
        ),
      ),
    );

    expect(_highlightedRowCount(tester), 2);
  });

  testWidgets('playback bar exposes playback and navigation actions', (
    tester,
  ) async {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7').goPrevious();
    final calls = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            isPlaying: false,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
            onTogglePlayback: () => calls.add('play'),
            onGoFirst: () => calls.add('first'),
            onGoPrevious: () => calls.add('previous'),
            onGoNext: () => calls.add('next'),
            onGoLast: () => calls.add('last'),
          ),
        ),
      ),
    );

    expect(find.text('\u64ad\u653e'), findsOneWidget);
    final buttons = find.byType(OutlinedButton);
    for (var index = 0; index < 5; index += 1) {
      await tester.tap(buttons.at(index));
      await tester.pump();
    }

    expect(calls, ['play', 'first', 'previous', 'next', 'last']);
  });

  testWidgets('playback bar shows pause while playing', (tester) async {
    final tree = GameRecordTree.initial(
      FenCodec.parse(startFen),
    ).addMove('h2e2');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameRecordNavigationView(
            tree: tree,
            isPlaying: true,
            onSelectNode: (_) {},
            onSelectBranch: (_) {},
            onCommentChanged: (_) {},
            onTogglePlayback: () {},
            onGoFirst: () {},
            onGoPrevious: () {},
            onGoNext: () {},
            onGoLast: () {},
          ),
        ),
      ),
    );

    expect(find.text('\u6682\u505c'), findsOneWidget);
  });
}

int _highlightedRowCount(WidgetTester tester) {
  return tester
      .widgetList<Material>(find.byType(Material))
      .where((material) => material.color == const Color(0xFFE8E6FF))
      .length;
}

String _commentText(WidgetTester tester) {
  return tester.widget<TextField>(find.byType(TextField)).controller?.text ??
      '';
}

GameRecordTree _linearTree({required int currentPly, required int totalPly}) {
  const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
  final now = DateTime(2026, 6, 14, 12);
  final nodes = <String, GameNode>{};
  nodes['root'] = const GameNode(
    id: 'root',
    parentId: null,
    ply: 0,
    beforeFen: null,
    afterFen: fen,
    moveUci: null,
    moveText: '开始',
    comment: '',
    children: ['n1'],
    mainChildId: 'n1',
  );
  for (var ply = 1; ply <= totalPly; ply += 1) {
    final id = 'n$ply';
    final nextId = ply == totalPly ? null : 'n${ply + 1}';
    nodes[id] = GameNode(
      id: id,
      parentId: ply == 1 ? 'root' : 'n${ply - 1}',
      ply: ply,
      beforeFen: fen,
      afterFen: fen,
      moveUci: 'h2e2',
      moveText: '第$ply步',
      comment: '',
      children: nextId == null ? const [] : [nextId],
      mainChildId: nextId,
    );
  }

  return GameRecordTree(
    GameRecord(
      id: 'test-record',
      title: '测试棋谱',
      createdAt: now,
      updatedAt: now,
      initialFen: fen,
      rootNodeId: 'root',
      currentNodeId: 'n$currentPly',
      nodes: Map.unmodifiable(nodes),
    ),
  );
}
