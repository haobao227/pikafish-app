import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
