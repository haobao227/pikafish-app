import 'package:flutter/material.dart';

import '../domain/piece.dart';
import '../domain/position_state.dart';
import '../domain/square.dart';
import 'board_painter.dart';

typedef BoardPieceBuilder =
    Widget Function(
      BuildContext context,
      Piece piece,
      BoardSquare square,
      double diameter,
    );

class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.position,
    this.arrows = const <BoardArrow>[],
    this.pieceBuilder,
    this.backgroundColor = const Color(0xFFE3D19C),
  });

  final PositionState position;
  final List<BoardArrow> arrows;
  final BoardPieceBuilder? pieceBuilder;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: BoardSquare.fileCount / BoardSquare.rankCount,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final layout = XiangqiBoardLayout.fromSize(size);

          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                painter: BoardPainter(
                  arrows: arrows,
                  backgroundColor: backgroundColor,
                ),
              ),
              for (var rank = 0; rank < BoardSquare.rankCount; rank += 1)
                for (var file = 0; file < BoardSquare.fileCount; file += 1)
                  if (position.pieceAt(file, rank) case final piece?)
                    _PositionedPiece(
                      piece: piece,
                      square: BoardSquare(file, rank),
                      layout: layout,
                      builder: pieceBuilder,
                    ),
            ],
          );
        },
      ),
    );
  }
}

class _PositionedPiece extends StatelessWidget {
  const _PositionedPiece({
    required this.piece,
    required this.square,
    required this.layout,
    required this.builder,
  });

  final Piece piece;
  final BoardSquare square;
  final XiangqiBoardLayout layout;
  final BoardPieceBuilder? builder;

  @override
  Widget build(BuildContext context) {
    final center = layout.intersection(square.file, square.rank);
    final diameter = layout.pieceDiameter;

    return Positioned(
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child:
          builder?.call(context, piece, square, diameter) ??
          _PieceDisc(piece: piece, diameter: diameter),
    );
  }
}

class _PieceDisc extends StatelessWidget {
  const _PieceDisc({required this.piece, required this.diameter});

  final Piece piece;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final isRed = piece.color == PieceColor.red;
    final foreground = isRed
        ? const Color(0xFFB3261E)
        : const Color(0xFF222222);
    final border = isRed ? const Color(0xFFC95A4E) : const Color(0xFF4A4A4A);
    final fontSize = diameter * 0.46;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6D8),
        shape: BoxShape.circle,
        border: Border.all(color: border, width: diameter * 0.055),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: diameter * 0.09,
            offset: Offset(0, diameter * 0.035),
          ),
        ],
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _pieceLabel(piece),
            maxLines: 1,
            overflow: TextOverflow.visible,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: foreground,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }

  static String _pieceLabel(Piece piece) {
    return switch ((piece.color, piece.role)) {
      (PieceColor.red, PieceRole.king) => '帅',
      (PieceColor.red, PieceRole.advisor) => '仕',
      (PieceColor.red, PieceRole.bishop) => '相',
      (PieceColor.red, PieceRole.knight) => '马',
      (PieceColor.red, PieceRole.rook) => '车',
      (PieceColor.red, PieceRole.cannon) => '炮',
      (PieceColor.red, PieceRole.pawn) => '兵',
      (PieceColor.black, PieceRole.king) => '将',
      (PieceColor.black, PieceRole.advisor) => '士',
      (PieceColor.black, PieceRole.bishop) => '象',
      (PieceColor.black, PieceRole.knight) => '马',
      (PieceColor.black, PieceRole.rook) => '车',
      (PieceColor.black, PieceRole.cannon) => '炮',
      (PieceColor.black, PieceRole.pawn) => '卒',
    };
  }
}
