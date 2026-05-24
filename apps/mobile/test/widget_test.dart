import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';

void main() {
  testWidgets('shows analysis screen prototype', (WidgetTester tester) async {
    await tester.pumpWidget(const PikafishApp());

    expect(find.text('Pikafish'), findsOneWidget);
    expect(find.text('\u{8F66}'), findsWidgets);
    expect(find.text('\u6df1\u5ea6'), findsOneWidget);
    expect(find.text('\u70ae\u4e8c\u5e73\u4e94'), findsOneWidget);
  });

  testWidgets('moves a legal piece by tapping source and target', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    final boardView = tester.widget<BoardView>(find.byType(BoardView));
    expect(boardView.position.pieceAt(7, 7), isNull);
    expect(
      boardView.position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
  });

  testWidgets('moves a legal piece by dragging source to target', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    final from = _boardPoint(tester, const BoardSquare(7, 7));
    final to = _boardPoint(tester, const BoardSquare(4, 7));
    await tester.dragFrom(from, to - from);
    await tester.pump();

    final boardView = tester.widget<BoardView>(find.byType(BoardView));
    expect(boardView.position.pieceAt(7, 7), isNull);
    expect(
      boardView.position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
  });
}

Offset _boardPoint(WidgetTester tester, BoardSquare square) {
  final boardFinder = find.byType(BoardView);
  final topLeft = tester.getTopLeft(boardFinder);
  final size = tester.getSize(boardFinder);
  final layout = XiangqiBoardLayout.fromSize(size);
  return topLeft + layout.intersection(square.file, square.rank);
}
