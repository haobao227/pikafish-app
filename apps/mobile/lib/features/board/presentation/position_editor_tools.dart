import 'package:flutter/material.dart';

import '../domain/piece.dart';

const positionEditorPiecePalette = [
  Piece(PieceColor.red, PieceRole.king),
  Piece(PieceColor.red, PieceRole.advisor),
  Piece(PieceColor.red, PieceRole.bishop),
  Piece(PieceColor.red, PieceRole.knight),
  Piece(PieceColor.red, PieceRole.rook),
  Piece(PieceColor.red, PieceRole.cannon),
  Piece(PieceColor.red, PieceRole.pawn),
  Piece(PieceColor.black, PieceRole.king),
  Piece(PieceColor.black, PieceRole.advisor),
  Piece(PieceColor.black, PieceRole.bishop),
  Piece(PieceColor.black, PieceRole.knight),
  Piece(PieceColor.black, PieceRole.rook),
  Piece(PieceColor.black, PieceRole.cannon),
  Piece(PieceColor.black, PieceRole.pawn),
];

class PositionPieceTool extends StatelessWidget {
  const PositionPieceTool({
    super.key,
    required this.piece,
    required this.selected,
    required this.onTap,
  });

  final Piece piece;
  final bool selected;
  final VoidCallback onTap;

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
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Image.asset(
              _pieceAsset(piece),
              width: 34,
              height: 34,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

class PositionEraseTool extends StatelessWidget {
  const PositionEraseTool({
    super.key,
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Tooltip(
      message: '\u79fb\u9664',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: const SizedBox.square(
            dimension: 46,
            child: Icon(Icons.clear_outlined),
          ),
        ),
      ),
    );
  }
}

String _pieceAsset(Piece piece) {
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
