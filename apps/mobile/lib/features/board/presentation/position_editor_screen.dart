import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/piece.dart';
import '../domain/position_state.dart';
import '../domain/position_validator.dart';
import '../domain/square.dart';
import '../domain/fen_codec.dart';
import 'board_painter.dart';
import 'position_editor_tools.dart';
import 'position_paste_dialog.dart';
import 'board_view.dart';

class PositionEditorScreen extends StatefulWidget {
  const PositionEditorScreen({super.key, required this.initialPosition});

  final PositionState initialPosition;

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
    final availableHeight = math.max(0.0, constraints.maxHeight - 16);
    final boardWidth = math.min(
      availableHeight * XiangqiBoardLayout.boardAspectRatio,
      constraints.maxWidth * 0.46,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: boardWidth, child: _buildBoard(boardWidth)),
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
        selectedSquare: null,
        onSquareTap: _editSquare,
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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: alignment,
      children: [
        for (final piece in positionEditorPiecePalette)
          PositionPieceTool(
            piece: piece,
            selected: piece == _selectedPiece,
            onTap: () {
              setState(() {
                _selectedPiece = piece;
                _errorText = null;
              });
            },
          ),
      ],
    );
  }

  Widget _buildEditorActions({required WrapAlignment alignment}) {
    return Wrap(
      alignment: alignment,
      spacing: 12,
      runSpacing: 8,
      children: [
        OutlinedButton(
          onPressed: _restoreStartingPosition,
          child: const Text('\u6062\u590d\u8d77\u59cb\u5c40\u9762'),
        ),
        OutlinedButton(
          onPressed: _clearBoard,
          child: const Text('\u6e05\u7a7a\u68cb\u76d8'),
        ),
        OutlinedButton(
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
        FilledButton(onPressed: _save, child: const Text('\u4fdd\u5b58')),
        OutlinedButton(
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

  void _editSquare(BoardSquare square) {
    final nextBoard = [for (final rank in _draft.board) List<Piece?>.of(rank)];
    nextBoard[square.rank][square.file] = _selectedPiece;

    setState(() {
      _draft = _draft.copyWith(board: nextBoard, mode: BoardMode.edit);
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
      _errorText = null;
    });
  }

  void _restoreStartingPosition() {
    setState(() {
      _draft = FenCodec.parse(_startingFen).copyWith(mode: BoardMode.edit);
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
