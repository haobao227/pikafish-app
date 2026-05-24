import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/piece.dart';
import '../domain/position_state.dart';
import '../domain/position_validator.dart';
import '../domain/square.dart';
import 'board_painter.dart';
import 'board_view.dart';

class PositionEditorScreen extends StatefulWidget {
  const PositionEditorScreen({super.key, required this.initialPosition});

  final PositionState initialPosition;

  @override
  State<PositionEditorScreen> createState() => _PositionEditorScreenState();
}

class _PositionEditorScreenState extends State<PositionEditorScreen> {
  late PositionState _draft = widget.initialPosition.copyWith(
    mode: BoardMode.edit,
  );
  Piece? _selectedPiece = const Piece(PieceColor.red, PieceRole.king);
  String? _errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('\u7f16\u8f91\u5c40\u9762'),
        actions: [
          TextButton(onPressed: _save, child: const Text('\u4fdd\u5b58')),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boardWidth = _editorBoardWidth(constraints);

            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: SizedBox(
                        width: boardWidth,
                        child: BoardView(
                          position: _draft,
                          selectedSquare: null,
                          onSquareTap: _editSquare,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<SideToMove>(
                      segments: const [
                        ButtonSegment(
                          value: SideToMove.red,
                          label: Text('\u7ea2\u65b9\u8d70'),
                        ),
                        ButtonSegment(
                          value: SideToMove.black,
                          label: Text('\u9ed1\u65b9\u8d70'),
                        ),
                      ],
                      selected: {_draft.sideToMove},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _draft = _draft.copyWith(
                            sideToMove: selection.single,
                          );
                          _errorText = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final piece in _piecePalette)
                          _PieceTool(
                            piece: piece,
                            selected: piece == _selectedPiece,
                            onTap: () {
                              setState(() {
                                _selectedPiece = piece;
                                _errorText = null;
                              });
                            },
                          ),
                        _EraseTool(
                          selected: _selectedPiece == null,
                          onTap: () {
                            setState(() {
                              _selectedPiece = null;
                              _errorText = null;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: _clearBoard,
                          child: const Text('\u6e05\u7a7a\u68cb\u76d8'),
                        ),
                        OutlinedButton(
                          onPressed: _restoreInitial,
                          child: const Text(
                            '\u6062\u590d\u5f53\u524d\u5c40\u9762',
                          ),
                        ),
                      ],
                    ),
                    if (_errorText case final errorText?) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorText,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  double _editorBoardWidth(BoxConstraints constraints) {
    const horizontalPadding = 24.0;
    final maxWidth = math.max(0.0, constraints.maxWidth - horizontalPadding);
    final heightBoundedWidth =
        constraints.maxHeight * 0.54 * XiangqiBoardLayout.boardAspectRatio;
    return math.min(maxWidth, heightBoundedWidth);
  }

  void _editSquare(BoardSquare square) {
    final nextBoard = [for (final rank in _draft.board) List<Piece?>.of(rank)];
    nextBoard[square.rank][square.file] = _selectedPiece;

    setState(() {
      _draft = _draft.copyWith(board: nextBoard, mode: BoardMode.edit);
      _errorText = null;
    });
  }

  void _clearBoard() {
    setState(() {
      _draft = PositionState.empty(
        sideToMove: _draft.sideToMove,
        mode: BoardMode.edit,
      );
      _errorText = null;
    });
  }

  void _restoreInitial() {
    setState(() {
      _draft = widget.initialPosition.copyWith(mode: BoardMode.edit);
      _errorText = null;
    });
  }

  void _save() {
    final validation = PositionValidator.validate(_draft);
    if (!validation.isValid) {
      setState(() {
        _errorText =
            '\u5c40\u9762\u4e0d\u5408\u6cd5\uff1a${validation.errors.join(', ')}';
      });
      return;
    }

    Navigator.of(context).pop(_draft.copyWith(mode: BoardMode.play));
  }
}

const _piecePalette = [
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

class _PieceTool extends StatelessWidget {
  const _PieceTool({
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

class _EraseTool extends StatelessWidget {
  const _EraseTool({required this.selected, required this.onTap});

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
