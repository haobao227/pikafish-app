import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/board_theme.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';

void main() {
  test('board arrows default to opaque colors', () {
    const arrow = BoardArrow(from: BoardSquare(7, 0), to: BoardSquare(6, 2));

    expect(arrow.color, const Color(0xFF2E7D32));
  });

  test('arrow segment points exactly to board intersections', () {
    final layout = XiangqiBoardLayout.fromSize(const Size(432, 472));
    const arrow = BoardArrow(from: BoardSquare(7, 0), to: BoardSquare(6, 2));

    final segment = layout.arrowSegment(arrow);

    expect(segment.start, layout.intersection(7, 0));
    expect(segment.end, layout.intersection(6, 2));
  });

  test('default board theme layout keeps original board coordinates', () {
    final layout = XiangqiBoardLayout.fromSize(const Size(432, 472));

    expect(layout.intersection(0, 0), const Offset(56, 56));
    expect(layout.intersection(8, 9), const Offset(376, 416));
    expect(layout.pieceDiameter, 42);
  });

  test('wood2 board theme layout uses calibrated source geometry', () {
    final theme = boardThemeById('wood2');
    final layout = XiangqiBoardLayout.fromSize(
      const Size(572, 626),
      themeLayout: theme.layout,
    );

    expect(layout.intersection(0, 0).dx, closeTo(66, 0.01));
    expect(layout.intersection(0, 0).dy, closeTo(66, 0.01));
    expect(layout.intersection(8, 9).dx, closeTo(505, 0.01));
    expect(layout.intersection(8, 9).dy, closeTo(559, 0.01));
    expect(layout.pieceDiameter, closeTo(52, 0.01));
    expect(theme.pieceScale, 1);
  });

  test('arrow painter can use selected theme geometry', () {
    final theme = boardThemeById('wood2');
    final layout = XiangqiBoardLayout.fromSize(
      const Size(572, 626),
      themeLayout: theme.layout,
    );
    const arrow = BoardArrow(from: BoardSquare(7, 7), to: BoardSquare(4, 7));

    final segment = layout.arrowSegment(arrow);

    expect(segment.start.dx, closeTo(450.125, 0.01));
    expect(segment.end.dx, closeTo(285.5, 0.01));
    expect(segment.start.dy, closeTo(449.4444444446, 0.01));
    expect(segment.end.dy, closeTo(449.4444444446, 0.01));
  });

  test('arrow geometry uses tapered shaft and notched tail', () {
    final layout = XiangqiBoardLayout.fromSize(const Size(432, 472));
    const arrow = BoardArrow(from: BoardSquare(1, 7), to: BoardSquare(6, 7));

    final geometry = BoardPainter.arrowGeometryForTest(layout, arrow);

    expect(geometry.end, layout.intersection(6, 7));
    expect(geometry.start.dy, closeTo(layout.intersection(1, 7).dy, 0.01));
    expect(geometry.tailNotch.dx, greaterThan(geometry.start.dx));
    expect(geometry.tailLeft.dx, closeTo(geometry.start.dx, 0.01));
    expect(geometry.tailRight.dx, closeTo(geometry.start.dx, 0.01));
    expect(geometry.tailLeft.dy, greaterThan(geometry.tailNotch.dy));
    expect(geometry.tailRight.dy, lessThan(geometry.tailNotch.dy));
    expect(
      (geometry.tailNotch - geometry.start).distance,
      lessThan(layout.cellSize * 0.14),
    );

    final shaftStartWidth =
        (geometry.shaftStartLeft - geometry.shaftStartRight).distance;
    final shaftEndWidth =
        (geometry.shaftEndLeft - geometry.shaftEndRight).distance;
    expect(shaftEndWidth, lessThan(shaftStartWidth));
  });

  test(
    'arrow painter does not draw darker outline outside filled shape',
    () async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(432, 472);

      const painter = BoardPainter(
        drawBoard: false,
        arrows: [
          BoardArrow(
            from: BoardSquare(1, 7),
            to: BoardSquare(6, 7),
            color: Color(0xFF4C5CDE),
          ),
        ],
      );

      painter.paint(canvas, size);
      final image = await recorder.endRecording().toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);

      expect(_pixelAlpha(bytes!, x: 150, y: 331, width: size.width.toInt()), 0);
    },
  );
}

int _pixelAlpha(
  ByteData bytes, {
  required int x,
  required int y,
  required int width,
}) {
  return bytes.getUint8(((y * width) + x) * 4 + 3);
}
