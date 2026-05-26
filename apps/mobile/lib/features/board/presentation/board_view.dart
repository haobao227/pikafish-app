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
typedef BoardSquareCallback = void Function(BoardSquare square);
typedef BoardMoveRequested = void Function(BoardSquare from, BoardSquare to);

class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.position,
    this.arrows = const <BoardArrow>[],
    this.pieceBuilder,
    this.backgroundColor = const Color(0xFFE3D19C),
    this.useAssetTheme = true,
    this.flipped = false,
    this.selectedSquare,
    this.onSquareTap,
    this.onMoveRequested,
  });

  final PositionState position;
  final List<BoardArrow> arrows;
  final BoardPieceBuilder? pieceBuilder;
  final Color backgroundColor;
  final bool useAssetTheme;
  final bool flipped;
  final BoardSquare? selectedSquare;
  final BoardSquareCallback? onSquareTap;
  final BoardMoveRequested? onMoveRequested;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  BoardSquare? _dragFrom;
  Offset? _pointerStart;
  Offset? _dragPosition;
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: XiangqiBoardLayout.boardAspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final layout = XiangqiBoardLayout.fromSize(size);
          final draggedPiece = !_isDragging || _dragFrom == null
              ? null
              : widget.position.pieceAt(_dragFrom!.file, _dragFrom!.rank);
          final displayArrows = widget.arrows
              .map(
                (arrow) => BoardArrow(
                  from: _displaySquare(arrow.from),
                  to: _displaySquare(arrow.to),
                  rank: arrow.rank,
                  color: arrow.color,
                ),
              )
              .toList(growable: false);

          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) =>
                _handlePointerDown(event.localPosition, layout),
            onPointerMove: (event) =>
                _handlePointerMove(event.localPosition, layout),
            onPointerUp: (event) =>
                _handlePointerUp(event.localPosition, layout),
            onPointerCancel: (event) =>
                _handlePointerCancel(event.localPosition, layout),
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                if (widget.useAssetTheme)
                  _BoardBackground(backgroundColor: widget.backgroundColor)
                else
                  CustomPaint(
                    painter: BoardPainter(
                      backgroundColor: widget.backgroundColor,
                    ),
                  ),
                CustomPaint(
                  painter: BoardPainter(
                    arrows: displayArrows,
                    backgroundColor: widget.backgroundColor,
                    drawBoard: false,
                  ),
                ),
                if (widget.selectedSquare case final selected?)
                  _SelectionMarker(
                    square: _displaySquare(selected),
                    layout: layout,
                  ),
                for (var rank = 0; rank < BoardSquare.rankCount; rank += 1)
                  for (var file = 0; file < BoardSquare.fileCount; file += 1)
                    if (widget.position.pieceAt(file, rank) case final piece?)
                      if (!_isDragging || _dragFrom != BoardSquare(file, rank))
                        _PositionedPiece(
                          piece: piece,
                          square: _displaySquare(BoardSquare(file, rank)),
                          layout: layout,
                          builder: widget.pieceBuilder,
                          useAssetTheme: widget.useAssetTheme,
                        ),
                if (draggedPiece != null && _dragPosition != null)
                  _FloatingPiece(
                    piece: draggedPiece,
                    position: _dragPosition!,
                    diameter: layout.pieceDiameter,
                    builder: widget.pieceBuilder,
                    square: _displaySquare(_dragFrom!),
                    useAssetTheme: widget.useAssetTheme,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _handlePointerDown(Offset localPosition, XiangqiBoardLayout layout) {
    final square = _squareAt(localPosition, layout);
    _pointerStart = localPosition;
    _dragPosition = localPosition;
    _dragFrom =
        widget.onMoveRequested != null &&
            square != null &&
            widget.position.pieceAt(square.file, square.rank) != null
        ? square
        : null;
    _isDragging = false;
  }

  void _handlePointerMove(Offset localPosition, XiangqiBoardLayout layout) {
    final start = _pointerStart;
    if (_dragFrom == null || start == null) {
      return;
    }

    final hasMovedEnough =
        (localPosition - start).distance > layout.cellSize * 0.18;
    setState(() {
      _isDragging = _isDragging || hasMovedEnough;
      _dragPosition = localPosition;
    });
  }

  void _handlePointerUp(Offset localPosition, XiangqiBoardLayout layout) {
    if (_finishPointerMove(localPosition, layout)) {
      return;
    }

    final square = _squareAt(localPosition, layout);
    if (square == null) {
      return;
    }
    widget.onSquareTap?.call(square);
  }

  void _handlePointerCancel(Offset localPosition, XiangqiBoardLayout layout) {
    if (_finishPointerMove(localPosition, layout)) {
      return;
    }

    _clearPointer();
  }

  bool _finishPointerMove(Offset localPosition, XiangqiBoardLayout layout) {
    final from = _dragFrom;
    final wasDragging = _isDragging;
    _clearPointer();

    if (!wasDragging || from == null) {
      return false;
    }

    final to = _squareAt(localPosition, layout);
    if (to == from) {
      return false;
    }

    if (to != null) {
      widget.onMoveRequested?.call(from, to);
    }

    return true;
  }

  void _clearPointer() {
    if (_dragFrom == null && _dragPosition == null && _pointerStart == null) {
      return;
    }

    setState(() {
      _dragFrom = null;
      _pointerStart = null;
      _dragPosition = null;
      _isDragging = false;
    });
  }

  BoardSquare? _squareAt(Offset position, XiangqiBoardLayout layout) {
    final file = ((position.dx - layout.origin.dx) / layout.cellSize).round();
    final rank = ((position.dy - layout.origin.dy) / layout.cellSize).round();
    final square = BoardSquare(file, rank);
    if (!square.isInsideBoard) {
      return null;
    }

    final center = layout.intersection(file, rank);
    if ((position - center).distance > layout.cellSize * 0.65) {
      return null;
    }

    return _modelSquare(square);
  }

  BoardSquare _displaySquare(BoardSquare square) {
    if (!widget.flipped) {
      return square;
    }
    return BoardSquare(
      BoardSquare.fileCount - 1 - square.file,
      BoardSquare.rankCount - 1 - square.rank,
    );
  }

  BoardSquare _modelSquare(BoardSquare square) {
    return _displaySquare(square);
  }
}

class _BoardBackground extends StatelessWidget {
  const _BoardBackground({required this.backgroundColor});

  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      _BoardAssets.board,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) {
        return CustomPaint(
          painter: BoardPainter(backgroundColor: backgroundColor),
        );
      },
    );
  }
}

class _SelectionMarker extends StatelessWidget {
  const _SelectionMarker({required this.square, required this.layout});

  final BoardSquare square;
  final XiangqiBoardLayout layout;

  @override
  Widget build(BuildContext context) {
    final center = layout.intersection(square.file, square.rank);
    final diameter = layout.pieceDiameter * 1.12;

    return Positioned(
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Theme.of(context).colorScheme.primary,
              width: layout.cellSize * 0.055,
            ),
          ),
        ),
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
    required this.useAssetTheme,
  });

  final Piece piece;
  final BoardSquare square;
  final XiangqiBoardLayout layout;
  final BoardPieceBuilder? builder;
  final bool useAssetTheme;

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
          (useAssetTheme
              ? _PieceImage(piece: piece, diameter: diameter)
              : _PieceDisc(piece: piece, diameter: diameter)),
    );
  }
}

class _FloatingPiece extends StatelessWidget {
  const _FloatingPiece({
    required this.piece,
    required this.position,
    required this.diameter,
    required this.builder,
    required this.square,
    required this.useAssetTheme,
  });

  final Piece piece;
  final Offset position;
  final double diameter;
  final BoardPieceBuilder? builder;
  final BoardSquare square;
  final bool useAssetTheme;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx - diameter / 2,
      top: position.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.88,
          child:
              builder?.call(context, piece, square, diameter) ??
              (useAssetTheme
                  ? _PieceImage(piece: piece, diameter: diameter)
                  : _PieceDisc(piece: piece, diameter: diameter)),
        ),
      ),
    );
  }
}

class _PieceImage extends StatelessWidget {
  const _PieceImage({required this.piece, required this.diameter});

  final Piece piece;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      _BoardAssets.piece(piece),
      width: diameter,
      height: diameter,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) {
        return _PieceDisc(piece: piece, diameter: diameter);
      },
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
      (PieceColor.red, PieceRole.king) => '\u5e05',
      (PieceColor.red, PieceRole.advisor) => '\u4ed5',
      (PieceColor.red, PieceRole.bishop) => '\u76f8',
      (PieceColor.red, PieceRole.knight) => '\u9a6c',
      (PieceColor.red, PieceRole.rook) => '\u8f66',
      (PieceColor.red, PieceRole.cannon) => '\u70ae',
      (PieceColor.red, PieceRole.pawn) => '\u5175',
      (PieceColor.black, PieceRole.king) => '\u5c06',
      (PieceColor.black, PieceRole.advisor) => '\u58eb',
      (PieceColor.black, PieceRole.bishop) => '\u8c61',
      (PieceColor.black, PieceRole.knight) => '\u9a6c',
      (PieceColor.black, PieceRole.rook) => '\u8f66',
      (PieceColor.black, PieceRole.cannon) => '\u70ae',
      (PieceColor.black, PieceRole.pawn) => '\u5352',
    };
  }
}

class _BoardAssets {
  const _BoardAssets._();

  static const board = 'assets/board/board.png';

  static String piece(Piece piece) {
    final colorPrefix = piece.color == PieceColor.red ? 'r' : 'b';
    final roleSuffix = switch (piece.role) {
      PieceRole.king => 'k',
      PieceRole.advisor => 'a',
      PieceRole.bishop => 'b',
      PieceRole.knight => 'n',
      PieceRole.rook => 'r',
      PieceRole.cannon => 'c',
      PieceRole.pawn => 'p',
    };
    return 'assets/pieces/$colorPrefix$roleSuffix.png';
  }
}
