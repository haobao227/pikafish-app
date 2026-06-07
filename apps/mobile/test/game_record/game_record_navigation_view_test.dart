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

    await tester.tap(find.text('马8进7'));
    expect(selectedBranches, isNotEmpty);

    await tester.enterText(find.byType(TextField), '批注');
    expect(comments.last, '批注');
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
}

int _highlightedRowCount(WidgetTester tester) {
  return tester
      .widgetList<Material>(find.byType(Material))
      .where((material) => material.color == const Color(0xFFE8E6FF))
      .length;
}
