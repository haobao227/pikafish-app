import 'package:flutter/material.dart';

import '../domain/board_theme.dart';
import '../domain/piece.dart';

const positionEditorBlackPiecePalette = [
  Piece(PieceColor.black, PieceRole.king),
  Piece(PieceColor.black, PieceRole.pawn),
  Piece(PieceColor.black, PieceRole.advisor),
  Piece(PieceColor.black, PieceRole.bishop),
  Piece(PieceColor.black, PieceRole.rook),
  Piece(PieceColor.black, PieceRole.knight),
  Piece(PieceColor.black, PieceRole.cannon),
];

const positionEditorRedPiecePalette = [
  Piece(PieceColor.red, PieceRole.king),
  Piece(PieceColor.red, PieceRole.pawn),
  Piece(PieceColor.red, PieceRole.advisor),
  Piece(PieceColor.red, PieceRole.bishop),
  Piece(PieceColor.red, PieceRole.rook),
  Piece(PieceColor.red, PieceRole.knight),
  Piece(PieceColor.red, PieceRole.cannon),
];

const positionEditorPiecePalette = [
  ...positionEditorBlackPiecePalette,
  ...positionEditorRedPiecePalette,
];

class PositionPieceTool extends StatelessWidget {
  const PositionPieceTool({
    super.key,
    required this.piece,
    required this.selected,
    required this.onTap,
    this.boardThemeId = defaultBoardThemeId,
    this.extent = 42,
  });

  final Piece piece;
  final bool selected;
  final VoidCallback onTap;
  final String boardThemeId;
  final double extent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Tooltip(
      message: _pieceTooltip(piece),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.72)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: SizedBox.square(
            dimension: extent,
            child: Center(
              child: Image.asset(
                pieceAssetPath(boardThemeId, piece),
                width: extent - 4,
                height: extent - 4,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _pieceTooltip(Piece piece) {
  return switch ((piece.color, piece.role)) {
    (PieceColor.red, PieceRole.king) => '\u7ea2\u5e05',
    (PieceColor.red, PieceRole.advisor) => '\u7ea2\u4ed5',
    (PieceColor.red, PieceRole.bishop) => '\u7ea2\u76f8',
    (PieceColor.red, PieceRole.knight) => '\u7ea2\u9a6c',
    (PieceColor.red, PieceRole.rook) => '\u7ea2\u8f66',
    (PieceColor.red, PieceRole.cannon) => '\u7ea2\u70ae',
    (PieceColor.red, PieceRole.pawn) => '\u7ea2\u5175',
    (PieceColor.black, PieceRole.king) => '\u9ed1\u5c06',
    (PieceColor.black, PieceRole.advisor) => '\u9ed1\u58eb',
    (PieceColor.black, PieceRole.bishop) => '\u9ed1\u8c61',
    (PieceColor.black, PieceRole.knight) => '\u9ed1\u9a6c',
    (PieceColor.black, PieceRole.rook) => '\u9ed1\u8f66',
    (PieceColor.black, PieceRole.cannon) => '\u9ed1\u70ae',
    (PieceColor.black, PieceRole.pawn) => '\u9ed1\u5352',
  };
}
