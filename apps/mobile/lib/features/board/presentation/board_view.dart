import 'package:flutter/material.dart';

import '../domain/board_theme.dart';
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
    this.boardThemeId = defaultBoardThemeId,
    this.flipped = false,
    this.selectedSquare,
    this.lastMoveFromSquare,
    this.lastMoveSquare,
    this.onSquareTap,
    this.onMoveRequested,
  });

  final PositionState position;
  final List<BoardArrow> arrows;
  final BoardPieceBuilder? pieceBuilder;
  final Color backgroundColor;
  final bool useAssetTheme;
  final String boardThemeId;
  final bool flipped;
  final BoardSquare? selectedSquare;
  final BoardSquare? lastMoveFromSquare;
  final BoardSquare? lastMoveSquare;
  final BoardSquareCallback? onSquareTap;
  final BoardMoveRequested? onMoveRequested;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  Offset? _pointerStart;
  bool _pointerMovedAway = false;

  @override
  Widget build(BuildContext context) {
    final theme = boardThemeById(widget.boardThemeId);

    return AspectRatio(
      aspectRatio: theme.layout.aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final layout = XiangqiBoardLayout.fromSize(
            size,
            themeLayout: theme.layout,
          );
          final pieceDiameter = layout.pieceDiameter * theme.pieceScale;
          final markerDiameter = pieceDiameter * 1.12;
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
                  _BoardBackground(
                    backgroundColor: widget.backgroundColor,
                    boardThemeId: widget.boardThemeId,
                    theme: theme,
                  )
                else
                  CustomPaint(
                    painter: BoardPainter(
                      backgroundColor: widget.backgroundColor,
                      themeLayout: theme.layout,
                    ),
                  ),
                for (var rank = 0; rank < BoardSquare.rankCount; rank += 1)
                  for (var file = 0; file < BoardSquare.fileCount; file += 1)
                    if (widget.position.pieceAt(file, rank) case final piece?)
                      _PositionedPiece(
                        piece: piece,
                        square: _displaySquare(BoardSquare(file, rank)),
                        layout: layout,
                        diameter: pieceDiameter,
                        builder: widget.pieceBuilder,
                        useAssetTheme: widget.useAssetTheme,
                        boardThemeId: widget.boardThemeId,
                      ),
                if (displayArrows.isNotEmpty)
                  CustomPaint(
                    painter: BoardPainter(
                      arrows: displayArrows,
                      backgroundColor: widget.backgroundColor,
                      drawBoard: false,
                      themeLayout: theme.layout,
                    ),
                  ),
                if (widget.lastMoveFromSquare case final lastMoveFrom?)
                  _SquareMarker(
                    square: _displaySquare(lastMoveFrom),
                    layout: layout,
                    diameter: markerDiameter,
                    assetPath: lastMoveMaskAssetPath(widget.boardThemeId),
                    fallbackColor: const Color(0xFF22C55E),
                  ),
                if (widget.lastMoveSquare case final lastMove?)
                  _SquareMarker(
                    square: _displaySquare(lastMove),
                    layout: layout,
                    diameter: markerDiameter,
                    assetPath: lastMoveMaskAssetPath(widget.boardThemeId),
                    fallbackColor: const Color(0xFF22C55E),
                  ),
                if (widget.selectedSquare case final selected?)
                  _SquareMarker(
                    square: _displaySquare(selected),
                    layout: layout,
                    diameter: markerDiameter,
                    assetPath: selectionMaskAssetPath(widget.boardThemeId),
                    fallbackColor: Theme.of(context).colorScheme.primary,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _handlePointerDown(Offset localPosition, XiangqiBoardLayout layout) {
    _pointerStart = localPosition;
    _pointerMovedAway = false;
  }

  void _handlePointerMove(Offset localPosition, XiangqiBoardLayout layout) {
    final start = _pointerStart;
    if (start == null) {
      return;
    }

    _pointerMovedAway =
        _pointerMovedAway ||
        (localPosition - start).distance > layout.cellSize * 0.35;
  }

  void _handlePointerUp(Offset localPosition, XiangqiBoardLayout layout) {
    final movedAway = _pointerMovedAway;
    _clearPointer();
    if (movedAway) {
      return;
    }

    final square = _squareAt(localPosition, layout);
    if (square == null) {
      return;
    }
    widget.onSquareTap?.call(square);
  }

  void _handlePointerCancel(Offset localPosition, XiangqiBoardLayout layout) {
    _clearPointer();
  }

  void _clearPointer() {
    if (_pointerStart == null && !_pointerMovedAway) {
      return;
    }

    _pointerStart = null;
    _pointerMovedAway = false;
  }

  BoardSquare? _squareAt(Offset position, XiangqiBoardLayout layout) {
    final file = ((position.dx - layout.origin.dx) / layout.cellWidth).round();
    final rank = ((position.dy - layout.origin.dy) / layout.cellHeight).round();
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
  const _BoardBackground({
    required this.backgroundColor,
    required this.boardThemeId,
    required this.theme,
  });

  final Color backgroundColor;
  final String boardThemeId;
  final BoardTheme theme;

  @override
  Widget build(BuildContext context) {
    final crop = theme.backgroundCrop;
    final path = boardAssetPath(boardThemeId);
    if (crop.isEmpty) {
      return _BoardImage(
        path: path,
        backgroundColor: backgroundColor,
        themeLayout: theme.layout,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final croppedWidth = theme.assetSourceWidth - crop.left - crop.right;
        final croppedHeight = theme.assetSourceHeight - crop.top - crop.bottom;
        final imageWidth =
            constraints.maxWidth * (theme.assetSourceWidth / croppedWidth);
        final imageHeight =
            constraints.maxHeight * (theme.assetSourceHeight / croppedHeight);
        final offset = Offset(
          -constraints.maxWidth * (crop.left / croppedWidth),
          -constraints.maxHeight * (crop.top / croppedHeight),
        );

        return ClipRect(
          child: Transform.translate(
            offset: offset,
            child: SizedBox(
              width: imageWidth,
              height: imageHeight,
              child: _BoardImage(
                path: path,
                backgroundColor: backgroundColor,
                themeLayout: theme.layout,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BoardImage extends StatelessWidget {
  const _BoardImage({
    required this.path,
    required this.backgroundColor,
    required this.themeLayout,
  });

  final String path;
  final Color backgroundColor;
  final BoardThemeLayout themeLayout;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      path,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.high,
      errorBuilder: (context, error, stackTrace) {
        return CustomPaint(
          painter: BoardPainter(
            backgroundColor: backgroundColor,
            themeLayout: themeLayout,
          ),
        );
      },
    );
  }
}

class _SquareMarker extends StatelessWidget {
  const _SquareMarker({
    required this.square,
    required this.layout,
    required this.diameter,
    required this.assetPath,
    required this.fallbackColor,
  });

  final BoardSquare square;
  final XiangqiBoardLayout layout;
  final double diameter;
  final String assetPath;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final center = layout.intersection(square.file, square.rank);

    return Positioned(
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child: IgnorePointer(
        child: Image.asset(
          assetPath,
          width: diameter,
          height: diameter,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) {
            return DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: fallbackColor,
                  width: layout.cellSize * 0.055,
                ),
              ),
            );
          },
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
    required this.diameter,
    required this.builder,
    required this.useAssetTheme,
    required this.boardThemeId,
  });

  final Piece piece;
  final BoardSquare square;
  final XiangqiBoardLayout layout;
  final double diameter;
  final BoardPieceBuilder? builder;
  final bool useAssetTheme;
  final String boardThemeId;

  @override
  Widget build(BuildContext context) {
    final center = layout.intersection(square.file, square.rank);

    return Positioned(
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child:
          builder?.call(context, piece, square, diameter) ??
          (useAssetTheme
              ? _PieceImage(
                  piece: piece,
                  diameter: diameter,
                  boardThemeId: boardThemeId,
                )
              : _PieceDisc(piece: piece, diameter: diameter)),
    );
  }
}

class _PieceImage extends StatelessWidget {
  const _PieceImage({
    required this.piece,
    required this.diameter,
    required this.boardThemeId,
  });

  final Piece piece;
  final double diameter;
  final String boardThemeId;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      pieceAssetPath(boardThemeId, piece),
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
