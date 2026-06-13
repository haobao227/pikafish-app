import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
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
    final tree = GameRecordTree.initial(FenCodec.parse(startFen)).addMove(
      'h2e2',
    );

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
