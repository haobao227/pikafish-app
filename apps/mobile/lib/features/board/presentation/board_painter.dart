import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/board_theme.dart';
import '../domain/square.dart';

class BoardArrow {
  const BoardArrow({
    required this.from,
    required this.to,
    this.rank = 0,
    this.color = const Color(0xFF2E7D32),
  });

  final BoardSquare from;
  final BoardSquare to;
  final int rank;
  final Color color;
}

class BoardArrowSegment {
  const BoardArrowSegment({required this.start, required this.end});

  final Offset start;
  final Offset end;
}

class BoardArrowGeometry {
  const BoardArrowGeometry({
    required this.start,
    required this.end,
    required this.headLeft,
    required this.headRight,
  });

  final Offset start;
  final Offset end;
  final Offset headLeft;
  final Offset headRight;
}

class XiangqiBoardLayout {
  const XiangqiBoardLayout({
    required this.origin,
    required this.cellWidth,
    required this.cellHeight,
    required this.pieceDiameter,
  });

  static const boardAspectRatio = 432 / 472;

  factory XiangqiBoardLayout.fromSize(
    Size size, {
    BoardThemeLayout themeLayout = defaultBoardThemeLayout,
  }) {
    final scale = math.min(
      size.width / themeLayout.sourceWidth,
      size.height / themeLayout.sourceHeight,
    );
    final origin = Offset(
      (size.width - themeLayout.sourceWidth * scale) / 2 +
          themeLayout.originX * scale,
      (size.height - themeLayout.sourceHeight * scale) / 2 +
          themeLayout.originY * scale,
    );

    return XiangqiBoardLayout(
      origin: origin,
      cellWidth: themeLayout.cellWidth * scale,
      cellHeight: themeLayout.cellHeight * scale,
      pieceDiameter: themeLayout.pieceDiameter * scale,
    );
  }

  final Offset origin;
  final double cellWidth;
  final double cellHeight;
  final double pieceDiameter;

  double get cellSize => math.min(cellWidth, cellHeight);

  Offset intersection(int file, int rank) {
    return origin + Offset(file * cellWidth, rank * cellHeight);
  }

  BoardArrowSegment arrowSegment(BoardArrow arrow) {
    return BoardArrowSegment(
      start: intersection(arrow.from.file, arrow.from.rank),
      end: intersection(arrow.to.file, arrow.to.rank),
    );
  }
}

class BoardPainter extends CustomPainter {
  const BoardPainter({
    this.backgroundColor = const Color(0xFFE3D19C),
    this.gridColor = const Color(0xFF3E2F20),
    this.arrows = const <BoardArrow>[],
    this.drawBoard = true,
    this.themeLayout = defaultBoardThemeLayout,
  });

  final Color backgroundColor;
  final Color gridColor;
  final List<BoardArrow> arrows;
  final bool drawBoard;
  final BoardThemeLayout themeLayout;

  static BoardArrowGeometry arrowGeometryForTest(
    XiangqiBoardLayout layout,
    BoardArrow arrow,
  ) {
    return _arrowGeometry(layout, arrow);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final layout = XiangqiBoardLayout.fromSize(size, themeLayout: themeLayout);

    if (drawBoard) {
      final bounds = Offset.zero & size;
      final boardRect = Rect.fromPoints(
        layout.intersection(0, 0),
        layout.intersection(
          BoardSquare.fileCount - 1,
          BoardSquare.rankCount - 1,
        ),
      );
      final backgroundPaint = Paint()..color = backgroundColor;
      final linePaint = Paint()
        ..color = gridColor
        ..strokeWidth = math.max(1, layout.cellSize * 0.025)
        ..style = PaintingStyle.stroke;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds,
          Radius.circular(layout.cellSize * 0.18),
        ),
        backgroundPaint,
      );

      _drawGrid(canvas, layout, linePaint);
      _drawPalaces(canvas, layout, linePaint);
      _drawRiver(canvas, layout, boardRect);
    }

    _drawArrows(canvas, layout);
  }

  void _drawGrid(Canvas canvas, XiangqiBoardLayout layout, Paint linePaint) {
    for (var rank = 0; rank < BoardSquare.rankCount; rank += 1) {
      canvas.drawLine(
        layout.intersection(0, rank),
        layout.intersection(BoardSquare.fileCount - 1, rank),
        linePaint,
      );
    }

    for (var file = 0; file < BoardSquare.fileCount; file += 1) {
      if (file == 0 || file == BoardSquare.fileCount - 1) {
        canvas.drawLine(
          layout.intersection(file, 0),
          layout.intersection(file, BoardSquare.rankCount - 1),
          linePaint,
        );
      } else {
        canvas.drawLine(
          layout.intersection(file, 0),
          layout.intersection(file, 4),
          linePaint,
        );
        canvas.drawLine(
          layout.intersection(file, 5),
          layout.intersection(file, BoardSquare.rankCount - 1),
          linePaint,
        );
      }
    }
  }

  void _drawPalaces(Canvas canvas, XiangqiBoardLayout layout, Paint linePaint) {
    canvas.drawLine(
      layout.intersection(3, 0),
      layout.intersection(5, 2),
      linePaint,
    );
    canvas.drawLine(
      layout.intersection(5, 0),
      layout.intersection(3, 2),
      linePaint,
    );
    canvas.drawLine(
      layout.intersection(3, 7),
      layout.intersection(5, 9),
      linePaint,
    );
    canvas.drawLine(
      layout.intersection(5, 7),
      layout.intersection(3, 9),
      linePaint,
    );
  }

  void _drawRiver(Canvas canvas, XiangqiBoardLayout layout, Rect boardRect) {
    final textStyle = TextStyle(
      color: gridColor.withValues(alpha: 0.34),
      fontSize: layout.cellSize * 0.34,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(
      text: TextSpan(text: '楚河        汉界', style: textStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: boardRect.width);
    textPainter.paint(
      canvas,
      Offset(
        boardRect.left + (boardRect.width - textPainter.width) / 2,
        layout.intersection(0, 4).dy +
            (layout.cellSize - textPainter.height) / 2,
      ),
    );
  }

  void _drawArrows(Canvas canvas, XiangqiBoardLayout layout) {
    final sortedArrows = List<BoardArrow>.of(arrows)
      ..sort((first, second) => first.rank.compareTo(second.rank));

    for (final arrow in sortedArrows) {
      if (!arrow.from.isInsideBoard || !arrow.to.isInsideBoard) {
        continue;
      }

      final geometry = _arrowGeometry(layout, arrow);
      if ((geometry.end - geometry.start).distance == 0) {
        continue;
      }

      _drawFilledArrowLayer(
        canvas,
        geometry,
        color: arrow.color.withValues(alpha: 0.70),
        shaftWidth: layout.cellSize * 0.18,
      );
      _drawArrowCenterLine(
        canvas: canvas,
        geometry: geometry,
        cellSize: layout.cellSize,
        color: arrow.color.withValues(alpha: 0.88),
      );
    }
  }

  static BoardArrowGeometry _arrowGeometry(
    XiangqiBoardLayout layout,
    BoardArrow arrow,
  ) {
    final segment = layout.arrowSegment(arrow);
    final vector = segment.end - segment.start;
    final distance = vector.distance;
    if (distance == 0) {
      return BoardArrowGeometry(
        start: segment.start,
        end: segment.end,
        headLeft: segment.end,
        headRight: segment.end,
      );
    }

    final direction = vector / distance;
    final normal = Offset(-direction.dy, direction.dx);
    final sourceAvoid = layout.pieceDiameter * 0.22;
    final minVisibleDistance = layout.cellSize * 0.55;
    final startInset = distance > sourceAvoid + minVisibleDistance
        ? sourceAvoid
        : math.max(0.0, distance - minVisibleDistance);
    final start = segment.start + direction * startInset;
    final end = segment.end;
    final headLength = layout.cellSize * 0.48;
    final headWidth = layout.cellSize * 0.48;
    final headBase = end - direction * headLength;

    return BoardArrowGeometry(
      start: start,
      end: end,
      headLeft: headBase + normal * (headWidth / 2),
      headRight: headBase - normal * (headWidth / 2),
    );
  }

  void _drawFilledArrowLayer(
    Canvas canvas,
    BoardArrowGeometry geometry, {
    required Color color,
    required double shaftWidth,
  }) {
    final vector = geometry.end - geometry.start;
    final distance = vector.distance;
    if (distance == 0) {
      return;
    }

    final direction = vector / distance;
    final normal = Offset(-direction.dy, direction.dx);
    final headLeft = geometry.headLeft;
    final headRight = geometry.headRight;
    final shaftEnd = (headLeft + headRight) / 2;
    final halfWidth = shaftWidth / 2;

    final path = Path()
      ..moveTo(
        geometry.start.dx + normal.dx * halfWidth,
        geometry.start.dy + normal.dy * halfWidth,
      )
      ..lineTo(
        shaftEnd.dx + normal.dx * halfWidth,
        shaftEnd.dy + normal.dy * halfWidth,
      )
      ..lineTo(headLeft.dx, headLeft.dy)
      ..lineTo(geometry.end.dx, geometry.end.dy)
      ..lineTo(headRight.dx, headRight.dy)
      ..lineTo(
        shaftEnd.dx - normal.dx * halfWidth,
        shaftEnd.dy - normal.dy * halfWidth,
      )
      ..lineTo(
        geometry.start.dx - normal.dx * halfWidth,
        geometry.start.dy - normal.dy * halfWidth,
      )
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _drawArrowCenterLine({
    required Canvas canvas,
    required BoardArrowGeometry geometry,
    required double cellSize,
    required Color color,
  }) {
    final vector = geometry.end - geometry.start;
    final distance = vector.distance;
    if (distance == 0) {
      return;
    }

    final direction = vector / distance;
    final lineStartInset = math.min(cellSize * 0.10, distance * 0.18);
    final lineEndInset = math.min(cellSize * 0.14, distance * 0.24);
    final start = geometry.start + direction * lineStartInset;
    final end = geometry.end - direction * lineEndInset;
    if ((end - start).distance <= 0) {
      return;
    }

    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = color
        ..strokeWidth = math.max(1, cellSize * 0.035)
        ..strokeCap = StrokeCap.butt
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) {
    return backgroundColor != oldDelegate.backgroundColor ||
        gridColor != oldDelegate.gridColor ||
        drawBoard != oldDelegate.drawBoard ||
        themeLayout != oldDelegate.themeLayout ||
        arrows != oldDelegate.arrows;
  }
}
