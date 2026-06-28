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
}
