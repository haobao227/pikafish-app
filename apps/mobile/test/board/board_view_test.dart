import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/board_theme.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';

void main() {
  group('BoardView', () {
    const startingFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    test('visible themes use calibrated visual piece scales', () {
      expect(boardThemeById('wood2').pieceScale, 1.0);
      expect(boardThemeById('default').pieceScale, 1.0);
      expect(boardThemeById('trial').pieceScale, 1.0);
      expect(boardThemeById('wood').pieceScale, closeTo(0.88, 0.001));
      expect(boardThemeById(defaultBoardThemeId).pieceScale, 1.0);
    });

    test('hidden or unknown themes fall back to the default theme', () {
      expect(boardThemeById('ink').id, 'wood2');
      expect(boardAssetPath('ink'), 'assets/themes/wood2/board/board.png');
    });

    test('trial theme uses original jpeg board asset', () {
      expect(boardThemeById('trial').id, 'trial');
      expect(boardAssetPath('trial'), 'assets/themes/trial/board/board.jpg');
      expect(boardThemeById('trial').layout.sourceWidth, 864);
      expect(boardThemeById('trial').layout.sourceHeight, 960);
    });

    test('wood theme uses refreshed original app assets', () {
      expect(boardThemeById('wood').id, 'wood');
      expect(boardAssetPath('wood'), 'assets/themes/wood/board/board.jpg');
      expect(boardThemeById('wood').layout.sourceWidth, 864);
      expect(boardThemeById('wood').layout.sourceHeight, 960);
      expect(boardThemeById('wood').layout.originX, 48);
      expect(boardThemeById('wood').layout.originY, 48);
      expect(boardThemeById('wood').layout.cellWidth, 96);
      expect(boardThemeById('wood').layout.cellHeight, 96);
      expect(boardThemeById('wood').layout.pieceDiameter, 96);
      expect(boardThemeById('wood').pieceScale, closeTo(0.88, 0.001));
    });

    test('trial theme reuses default marker mask assets', () {
      expect(
        selectionMaskAssetPath('trial'),
        'assets/themes/wood2/pieces/mask.png',
      );
      expect(
        lastMoveMaskAssetPath('trial'),
        'assets/themes/wood2/pieces/mask2.png',
      );
    });

    test('wood theme reuses default marker mask assets', () {
      expect(
        selectionMaskAssetPath('wood'),
        'assets/themes/wood2/pieces/mask.png',
      );
      expect(
        lastMoveMaskAssetPath('wood'),
        'assets/themes/wood2/pieces/mask2.png',
      );
    });

    testWidgets(
      'renders starting position with supplied board and piece assets',
      (tester) async {
        final position = FenCodec.parse(startingFen);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: BoardView(position: position)),
            ),
          ),
        );

        final aspectRatio = tester.widget<AspectRatio>(
          find.descendant(
            of: find.byType(BoardView),
            matching: find.byType(AspectRatio),
          ),
        );
        expect(aspectRatio.aspectRatio, 572 / 626);

        expect(
          _assetImageCount(tester, 'assets/themes/wood2/board/board.png'),
          1,
        );
        expect(
          _assetImageCount(tester, 'assets/themes/wood2/pieces/rr.png'),
          2,
        );
        expect(
          _assetImageCount(tester, 'assets/themes/wood2/pieces/br.png'),
          2,
        );
        expect(
          _assetImageCount(tester, 'assets/themes/wood2/pieces/rc.png'),
          2,
        );
        expect(
          _assetImageCount(tester, 'assets/themes/wood2/pieces/bc.png'),
          2,
        );
        expect(
          _assetImageCount(tester, 'assets/themes/wood2/pieces/rp.png'),
          5,
        );
        expect(
          _assetImageCount(tester, 'assets/themes/wood2/pieces/bp.png'),
          5,
        );
        expect(find.text('\u{8F66}'), findsNothing);
      },
    );

    testWidgets('uses the selected board theme id for assets', (tester) async {
      final position = FenCodec.parse(startingFen);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: BoardView(position: position, boardThemeId: 'default'),
            ),
          ),
        ),
      );

      expect(
        _assetImageCount(tester, 'assets/themes/default/board/board.png'),
        1,
      );
      expect(
        _assetImageCount(tester, 'assets/themes/default/pieces/rr.png'),
        2,
      );
    });

    testWidgets('uses themed masks for selected and last move squares', (
      tester,
    ) async {
      final position = FenCodec.parse(startingFen);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: BoardView(
                position: position,
                boardThemeId: 'wood2',
                selectedSquare: const BoardSquare(7, 7),
                lastMoveFromSquare: const BoardSquare(7, 7),
                lastMoveSquare: const BoardSquare(4, 7),
              ),
            ),
          ),
        ),
      );

      expect(
        _assetImageCount(tester, 'assets/themes/wood2/pieces/mask.png'),
        1,
      );
      expect(
        _assetImageCount(tester, 'assets/themes/wood2/pieces/mask2.png'),
        2,
      );
    });

    testWidgets('paints analysis arrows above pieces and below square masks', (
      tester,
    ) async {
      final position = FenCodec.parse(startingFen);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: BoardView(
                position: position,
                arrows: const [
                  BoardArrow(from: BoardSquare(7, 7), to: BoardSquare(4, 7)),
                ],
                lastMoveFromSquare: const BoardSquare(7, 7),
                lastMoveSquare: const BoardSquare(4, 7),
              ),
            ),
          ),
        ),
      );

      final stack = tester.widget<Stack>(
        find.descendant(
          of: find.byType(BoardView),
          matching: find.byType(Stack),
        ),
      );
      final pieceIndex = stack.children.indexWhere(
        (child) => child.runtimeType.toString() == '_PositionedPiece',
      );
      final arrowIndex = stack.children.indexWhere((child) {
        if (child is! CustomPaint || child.painter is! BoardPainter) {
          return false;
        }
        final painter = child.painter! as BoardPainter;
        return !painter.drawBoard && painter.arrows.isNotEmpty;
      });
      final markerIndex = stack.children.indexWhere(
        (child) => child.runtimeType.toString() == '_SquareMarker',
      );

      expect(pieceIndex, isNonNegative);
      expect(arrowIndex, isNonNegative);
      expect(markerIndex, isNonNegative);
      expect(arrowIndex, greaterThan(pieceIndex));
      expect(arrowIndex, lessThan(markerIndex));
    });

    test('B+ arrow geometry starts inside source and points at target', () {
      const size = Size(360, 393.3333333333);
      final layout = XiangqiBoardLayout.fromSize(size);
      const arrow = BoardArrow(from: BoardSquare(1, 2), to: BoardSquare(4, 2));

      final geometry = BoardPainter.arrowGeometryForTest(layout, arrow);
      final raw = layout.arrowSegment(arrow);

      expect(geometry.start.dx, greaterThan(raw.start.dx));
      expect(geometry.start.dy, raw.start.dy);
      expect(geometry.end.dx, raw.end.dx);
      expect(geometry.end.dy, raw.end.dy);
      expect((geometry.end - geometry.start).distance, greaterThan(0));
    });

    test('keeps Chinese labels encoded as UTF-8 text', () {
      const labels = [
        '\u{5E05}',
        '\u{4ED5}',
        '\u{76F8}',
        '\u{9A6C}',
        '\u{8F66}',
        '\u{70AE}',
        '\u{5175}',
        '\u{5C06}',
        '\u{58EB}',
        '\u{8C61}',
        '\u{5352}',
      ];
      final invalidSentinels = [
        String.fromCharCode(0xFFFD),
        String.fromCharCodes([0x940A, 0x764]),
        String.fromCharCodes([0x9A9E, 0x9E]),
        String.fromCharCode(0x934F),
      ];

      for (final label in labels) {
        for (final sentinel in invalidSentinels) {
          expect(label, isNot(contains(sentinel)));
        }
      }
    });

    testWidgets('reports board square taps', (tester) async {
      final position = FenCodec.parse(startingFen);
      final taps = <BoardSquare>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 400,
                child: BoardView(position: position, onSquareTap: taps.add),
              ),
            ),
          ),
        ),
      );

      await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));

      expect(taps, [const BoardSquare(7, 7)]);
    });

    testWidgets(
      'treats a jittery press that ends on the same square as a tap',
      (tester) async {
        final position = FenCodec.parse(startingFen);
        final taps = <BoardSquare>[];
        final moves = <({BoardSquare from, BoardSquare to})>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  height: 400,
                  child: BoardView(
                    position: position,
                    onSquareTap: taps.add,
                    onMoveRequested: (from, to) {
                      moves.add((from: from, to: to));
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          _boardPoint(tester, const BoardSquare(7, 7)),
        );
        await gesture.moveBy(const Offset(10, 0));
        await gesture.up();
        await tester.pump();

        expect(taps, [const BoardSquare(7, 7)]);
        expect(moves, isEmpty);
      },
    );

    testWidgets('does not move pieces by dragging', (tester) async {
      final position = FenCodec.parse(startingFen);
      final moves = <({BoardSquare from, BoardSquare to})>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 400,
                child: BoardView(
                  position: position,
                  onMoveRequested: (from, to) {
                    moves.add((from: from, to: to));
                  },
                ),
              ),
            ),
          ),
        ),
      );

      final from = _boardPoint(tester, const BoardSquare(7, 7));
      final to = _boardPoint(tester, const BoardSquare(4, 7));
      await tester.dragFrom(from, to - from);
      await tester.pump();

      expect(moves, isEmpty);
    });

    testWidgets('does not move pieces when Android cancels the pointer', (
      tester,
    ) async {
      final position = FenCodec.parse(startingFen);
      final moves = <({BoardSquare from, BoardSquare to})>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 400,
                child: BoardView(
                  position: position,
                  onMoveRequested: (from, to) {
                    moves.add((from: from, to: to));
                  },
                ),
              ),
            ),
          ),
        ),
      );

      final from = _boardPoint(tester, const BoardSquare(7, 7));
      final to = _boardPoint(tester, const BoardSquare(4, 7));
      final gesture = await tester.startGesture(from);
      await gesture.moveTo(to);
      await gesture.cancel();
      await tester.pump();

      expect(moves, isEmpty);
    });
  });
}

Offset _boardPoint(WidgetTester tester, BoardSquare square) {
  final boardFinder = find.byType(BoardView);
  final topLeft = tester.getTopLeft(boardFinder);
  final size = tester.getSize(boardFinder);
  final boardView = tester.widget<BoardView>(boardFinder);
  final layout = XiangqiBoardLayout.fromSize(
    size,
    themeLayout: boardThemeById(boardView.boardThemeId).layout,
  );
  return topLeft + layout.intersection(square.file, square.rank);
}

int _assetImageCount(WidgetTester tester, String assetName) {
  return tester
      .widgetList<Image>(find.byType(Image))
      .where(
        (image) =>
            image.image is AssetImage &&
            (image.image as AssetImage).assetName == assetName,
      )
      .length;
}
