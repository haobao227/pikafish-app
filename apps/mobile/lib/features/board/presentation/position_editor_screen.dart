import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/board_theme.dart';
import '../domain/piece.dart';
import '../domain/position_state.dart';
import '../domain/position_validator.dart';
import '../domain/square.dart';
import '../domain/fen_codec.dart';
import 'position_editor_tools.dart';
import 'position_paste_dialog.dart';
import 'board_view.dart';

class PositionEditorScreen extends StatefulWidget {
  const PositionEditorScreen({
    super.key,
    required this.initialPosition,
    this.boardThemeId = defaultBoardThemeId,
  });

  final PositionState initialPosition;
  final String boardThemeId;

  @override
  State<PositionEditorScreen> createState() => _PositionEditorScreenState();
}

class _PositionEditorScreenState extends State<PositionEditorScreen> {
  static const _startingFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late PositionState _draft = widget.initialPosition.copyWith(
    mode: BoardMode.edit,
  );
  Piece? _selectedPiece = const Piece(PieceColor.red, PieceRole.king);
  BoardSquare? _selectedBoardSquare;
  String? _errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('\u7f16\u8f91\u5c40\u9762')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useSideBySide =
                constraints.maxWidth >= 700 &&
                constraints.maxWidth > constraints.maxHeight;
            if (useSideBySide) {
              return _buildSideBySideEditor(theme, constraints);
            }

            return _buildStackedEditor(theme, constraints);
          },
        ),
      ),
    );
  }

  Widget _buildStackedEditor(ThemeData theme, BoxConstraints constraints) {
    final boardWidth = _editorBoardWidth(constraints);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: _buildInstructionText(theme),
          ),
          Center(child: _buildBoard(boardWidth)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPiecePalette(alignment: WrapAlignment.center),
                const SizedBox(height: 12),
                _buildEditorActions(alignment: WrapAlignment.center),
                const SizedBox(height: 12),
                _buildTurnSelector(),
                const SizedBox(height: 18),
                _buildSaveCancelActions(alignment: WrapAlignment.center),
                _buildErrorText(theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSideBySideEditor(ThemeData theme, BoxConstraints constraints) {
    final availableHeight = math.max(0.0, constraints.maxHeight - 56);
    final boardTheme = boardThemeById(widget.boardThemeId);
    final boardWidth = math.min(
      availableHeight * boardTheme.layout.aspectRatio,
      constraints.maxWidth * 0.46,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: boardWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildInstructionText(theme),
                const SizedBox(height: 4),
                _buildBoard(boardWidth),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTurnSelector(),
                  const SizedBox(height: 10),
                  _buildPiecePalette(alignment: WrapAlignment.start),
                  const SizedBox(height: 10),
                  _buildEditorActions(alignment: WrapAlignment.start),
                  const SizedBox(height: 14),
                  _buildSaveCancelActions(alignment: WrapAlignment.start),
                  _buildErrorText(theme),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(double width) {
    return SizedBox(
      width: width,
      child: BoardView(
        position: _draft,
        boardThemeId: widget.boardThemeId,
        selectedSquare: _selectedBoardSquare,
        onSquareTap: _editSquare,
      ),
    );
  }

  Widget _buildInstructionText(ThemeData theme) {
    return Text(
      '\u9009\u4e2d\u68cb\u5b50\u540e,\u70b9\u51fb\u4e0b\u65b9\u68cb\u76d2,\u53ef\u4ee5\u79fb\u9664\u8be5\u68cb\u5b50\u3002',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: const Color(0xFF1D2AA6),
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.1,
      ),
    );
  }

  Widget _buildTurnSelector() {
    return SegmentedButton<SideToMove>(
      segments: const [
        ButtonSegment(value: SideToMove.red, label: Text('\u7ea2\u65b9\u8d70')),
        ButtonSegment(
          value: SideToMove.black,
          label: Text('\u9ed1\u65b9\u8d70'),
        ),
      ],
      selected: {_draft.sideToMove},
      onSelectionChanged: (selection) {
        setState(() {
          _draft = _draft.copyWith(sideToMove: selection.single);
          _errorText = null;
        });
      },
    );
  }

  Widget _buildPiecePalette({required WrapAlignment alignment}) {
    final align = alignment == WrapAlignment.start
        ? Alignment.centerLeft
        : Alignment.center;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 360.0;
        final toolExtent = ((availableWidth - 44) / 7)
            .clamp(34.0, 42.0)
            .toDouble();

        return Align(
          alignment: align,
          child: SizedBox(
            height: toolExtent * 2 + 4,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: toolExtent * 7,
                  child: Column(
                    children: [
                      _buildPaletteRow(
                        positionEditorBlackPiecePalette,
                        toolExtent,
                      ),
                      const SizedBox(height: 4),
                      _buildPaletteRow(
                        positionEditorRedPiecePalette,
                        toolExtent,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _PieceBoxBlank(
                    enabled: _selectedBoardSquare != null,
                    onTap: _removeSelectedBoardPiece,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaletteRow(List<Piece> pieces, double toolExtent) {
    return SizedBox(
      height: toolExtent,
      child: Row(
        children: [
          for (final piece in pieces)
            PositionPieceTool(
              piece: piece,
              selected: piece == _selectedPiece,
              boardThemeId: widget.boardThemeId,
              extent: toolExtent,
              onTap: () {
                setState(() {
                  _selectedPiece = piece;
                  _selectedBoardSquare = null;
                  _errorText = null;
                });
              },
            ),
        ],
      ),
    );
  }

  Widget _buildEditorActions({required WrapAlignment alignment}) {
    return Wrap(
      alignment: alignment,
      spacing: 12,
      runSpacing: 8,
      children: [
        OutlinedButton(
          style: _editorButtonStyle(),
          onPressed: _restoreStartingPosition,
          child: const Text('\u6062\u590d\u8d77\u59cb\u5c40\u9762'),
        ),
        OutlinedButton(
          style: _editorButtonStyle(),
          onPressed: _clearBoard,
          child: const Text('\u6e05\u7a7a\u68cb\u76d8'),
        ),
        OutlinedButton(
          style: _editorButtonStyle(),
          onPressed: _pastePosition,
          child: const Text('\u7c98\u8d34\u5c40\u9762'),
        ),
      ],
    );
  }

  Widget _buildSaveCancelActions({required WrapAlignment alignment}) {
    return Wrap(
      alignment: alignment,
      spacing: 18,
      runSpacing: 8,
      children: [
        FilledButton(
          style: _editorButtonStyle(),
          onPressed: _save,
          child: const Text('\u4fdd\u5b58'),
        ),
        OutlinedButton(
          style: _editorButtonStyle(),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('\u53d6\u6d88'),
        ),
      ],
    );
  }

  Widget _buildErrorText(ThemeData theme) {
    if (_errorText case final errorText?) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          errorText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  double _editorBoardWidth(BoxConstraints constraints) {
    return math.max(0.0, constraints.maxWidth);
  }

  ButtonStyle _editorButtonStyle() {
    return const ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(104, 38)),
      visualDensity: VisualDensity.compact,
    );
  }

  void _editSquare(BoardSquare square) {
    final currentPiece = _draft.pieceAt(square.file, square.rank);
    if (currentPiece != null) {
      setState(() {
        _selectedPiece = null;
        _selectedBoardSquare = square;
        _errorText = null;
      });
      return;
    }

    final selectedBoardSquare = _selectedBoardSquare;
    if (selectedBoardSquare != null && _selectedPiece == null) {
      _moveSelectedBoardPiece(from: selectedBoardSquare, to: square);
      return;
    }

    final selectedPiece = _selectedPiece;
    if (selectedPiece == null) {
      return;
    }

    final nextBoard = [for (final rank in _draft.board) List<Piece?>.of(rank)];
    nextBoard[square.rank][square.file] = selectedPiece;

    setState(() {
      _draft = _draft.copyWith(board: nextBoard, mode: BoardMode.edit);
      _selectedBoardSquare = square;
      _errorText = null;
    });
  }

  void _moveSelectedBoardPiece({
    required BoardSquare from,
    required BoardSquare to,
  }) {
    final movingPiece = _draft.pieceAt(from.file, from.rank);
    if (movingPiece == null) {
      setState(() {
        _selectedBoardSquare = null;
        _errorText = null;
      });
      return;
    }

    final nextBoard = [for (final rank in _draft.board) List<Piece?>.of(rank)];
    nextBoard[from.rank][from.file] = null;
    nextBoard[to.rank][to.file] = movingPiece;

    setState(() {
      _draft = _draft.copyWith(board: nextBoard, mode: BoardMode.edit);
      _selectedBoardSquare = to;
      _errorText = null;
    });
  }

  void _removeSelectedBoardPiece() {
    final selectedBoardSquare = _selectedBoardSquare;
    if (selectedBoardSquare == null) {
      return;
    }

    final nextBoard = [for (final rank in _draft.board) List<Piece?>.of(rank)];
    nextBoard[selectedBoardSquare.rank][selectedBoardSquare.file] = null;

    setState(() {
      _draft = _draft.copyWith(board: nextBoard, mode: BoardMode.edit);
      _selectedBoardSquare = null;
      _errorText = null;
    });
  }

  void _clearBoard() {
    final nextBoard = List.generate(
      BoardSquare.rankCount,
      (_) => List<Piece?>.filled(BoardSquare.fileCount, null),
    );
    nextBoard[0][4] = const Piece(PieceColor.black, PieceRole.king);
    nextBoard[9][4] = const Piece(PieceColor.red, PieceRole.king);

    setState(() {
      _draft = PositionState(
        board: nextBoard,
        sideToMove: _draft.sideToMove,
        mode: BoardMode.edit,
      );
      _selectedBoardSquare = null;
      _errorText = null;
    });
  }

  void _restoreStartingPosition() {
    setState(() {
      _draft = FenCodec.parse(_startingFen).copyWith(mode: BoardMode.edit);
      _selectedBoardSquare = null;
      _errorText = null;
    });
  }

  Future<void> _pastePosition() async {
    final position = await showDialog<PositionState>(
      context: context,
      builder: (context) => const PositionPasteDialog(),
    );
    if (!mounted || position == null) {
      return;
    }

    setState(() {
      _draft = position.copyWith(mode: BoardMode.edit);
      _selectedBoardSquare = null;
      _errorText = null;
    });
  }

  void _save() {
    final validation = PositionValidator.validate(_draft);
    if (!validation.isValid) {
      setState(() {
        _errorText =
            '\u5c40\u9762\u4e0d\u5408\u6cd5\uff1a${PositionValidator.messageFor(validation.errors.first)}';
      });
      return;
    }

    Navigator.of(context).pop(_draft.copyWith(mode: BoardMode.play));
  }
}

class _PieceBoxBlank extends StatelessWidget {
  const _PieceBoxBlank({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      key: const ValueKey('position_editor_piece_box_blank'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: enabled
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.16)
              : const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(6),
          border: enabled
              ? Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.45),
                )
              : null,
        ),
      ),
    );
  }
}
