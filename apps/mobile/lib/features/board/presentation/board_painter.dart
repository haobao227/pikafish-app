import 'dart:math' as math;

import 'package:flutter/material.dart';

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

class XiangqiBoardLayout {
  const XiangqiBoardLayout({
    required this.origin,
    required this.cellSize,
    required this.pieceDiameter,
  });

  static const boardAspectRatio = 432 / 472;

  factory XiangqiBoardLayout.fromSize(Size size) {
    const sourceWidth = 432.0;
    const sourceHeight = 472.0;
    const sourceOrigin = Offset(56, 56);
    const sourceCellSize = 40.0;
    const sourcePieceDiameter = 42.0;

    final scale = math.min(
      size.width / sourceWidth,
      size.height / sourceHeight,
    );
    final origin = Offset(
      (size.width - sourceWidth * scale) / 2 + sourceOrigin.dx * scale,
      (size.height - sourceHeight * scale) / 2 + sourceOrigin.dy * scale,
    );

    return XiangqiBoardLayout(
      origin: origin,
      cellSize: sourceCellSize * scale,
      pieceDiameter: sourcePieceDiameter * scale,
    );
  }

  final Offset origin;
  final double cellSize;
  final double pieceDiameter;

  Offset intersection(int file, int rank) {
    return origin + Offset(file * cellSize, rank * cellSize);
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
  });

  final Color backgroundColor;
  final Color gridColor;
  final List<BoardArrow> arrows;
  final bool drawBoard;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = XiangqiBoardLayout.fromSize(size);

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

      final segment = layout.arrowSegment(arrow);
      final vector = segment.end - segment.start;
      final distance = vector.distance;
      if (distance == 0) {
        continue;
      }

      final direction = vector / distance;
      final arrowStart = segment.start;
      final arrowEnd = segment.end;
      final paint = Paint()
        ..color = arrow.color.withValues(alpha: 1)
        ..strokeWidth = layout.cellSize * 0.12
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(arrowStart, arrowEnd, paint);

      final angle = math.atan2(direction.dy, direction.dx);
      final headLength = layout.cellSize * 0.32;
      final headAngle = math.pi / 7;
      final path = Path()
        ..moveTo(arrowEnd.dx, arrowEnd.dy)
        ..lineTo(
          arrowEnd.dx - headLength * math.cos(angle - headAngle),
          arrowEnd.dy - headLength * math.sin(angle - headAngle),
        )
        ..moveTo(arrowEnd.dx, arrowEnd.dy)
        ..lineTo(
          arrowEnd.dx - headLength * math.cos(angle + headAngle),
          arrowEnd.dy - headLength * math.sin(angle + headAngle),
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) {
    return backgroundColor != oldDelegate.backgroundColor ||
        gridColor != oldDelegate.gridColor ||
        drawBoard != oldDelegate.drawBoard ||
        arrows != oldDelegate.arrows;
  }
}
