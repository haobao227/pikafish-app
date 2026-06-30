import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/board_theme.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';
import 'package:pikafish_mobile/features/board/presentation/position_editor_screen.dart';

void main() {
  testWidgets('editor keeps compact action layout and side selector labels', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: PositionEditorScreen(
          initialPosition: FenCodec.parse(
            'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
          ),
        ),
      ),
    );

    expect(find.text('选中棋子后,点击下方棋盒,可以移除该棋子。'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('position_editor_piece_box_blank')),
      findsOneWidget,
    );
    expect(find.text('恢复起始局面'), findsOneWidget);
    expect(find.text('清空棋盘'), findsOneWidget);
    expect(find.text('粘贴局面'), findsOneWidget);
    expect(find.text('红方走'), findsOneWidget);
    expect(find.text('黑方走'), findsOneWidget);

    await tester.ensureVisible(find.text('保存'));
    expect(find.text('保存'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
  });

  testWidgets('blocks saving an edited position with too many red rooks', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Object? poppedValue;
    final invalidPosition = FenCodec.parse('4k4/9/9/9/4p4/9/9/9/9/RRBAKABRR w');

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                poppedValue = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PositionEditorScreen(initialPosition: invalidPosition),
                  ),
                );
              },
              child: const Text('open editor'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open editor'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('保存'));
    await tester.tap(find.text('保存'));
    await tester.pump();

    expect(find.text('局面不合法：红方车数量不能超过 2 个'), findsOneWidget);
    expect(find.text('编辑局面'), findsOneWidget);
    expect(poppedValue, isNull);
  });

  testWidgets('moves an existing board piece instead of copying it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: PositionEditorScreen(
          initialPosition: FenCodec.parse(
            'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
          ),
        ),
      ),
    );

    await tester.tapAt(_boardPoint(tester, const BoardSquare(0, 9)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(0, 8)));
    await tester.pump();

    final position = _currentBoard(tester).position;
    expect(position.pieceAt(0, 9), isNull);
    expect(position.pieceAt(0, 8), const Piece(PieceColor.red, PieceRole.rook));
  });
}

BoardView _currentBoard(WidgetTester tester) {
  return tester.widget<BoardView>(find.byType(BoardView));
}

Offset _boardPoint(WidgetTester tester, BoardSquare square) {
  final boardFinder = find.byType(BoardView);
  final boardView = tester.widget<BoardView>(boardFinder);
  final size = tester.getSize(boardFinder);
  final theme = boardThemeById(boardView.boardThemeId);
  final layout = XiangqiBoardLayout.fromSize(size, themeLayout: theme.layout);
  final renderBox = tester.renderObject<RenderBox>(boardFinder);
  return renderBox.localToGlobal(layout.intersection(square.file, square.rank));
}
