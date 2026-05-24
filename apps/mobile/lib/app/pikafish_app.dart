import 'package:flutter/material.dart';

import '../features/analysis/domain/analysis_state.dart';
import '../features/analysis/domain/move_line.dart';
import '../features/analysis/presentation/analysis_panel.dart';
import '../features/board/domain/fen_codec.dart';
import '../features/board/domain/move_rules.dart';
import '../features/board/domain/piece.dart';
import '../features/board/domain/position_state.dart';
import '../features/board/domain/square.dart';
import '../features/board/presentation/board_painter.dart';
import '../features/board/presentation/board_view.dart';

class PikafishApp extends StatelessWidget {
  const PikafishApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pikafish Analysis',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5A4)),
        useMaterial3: true,
      ),
      home: const _AnalysisHome(),
    );
  }
}

class _AnalysisHome extends StatefulWidget {
  const _AnalysisHome();

  @override
  State<_AnalysisHome> createState() => _AnalysisHomeState();
}

class _AnalysisHomeState extends State<_AnalysisHome> {
  static const _startingFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late PositionState _position = FenCodec.parse(_startingFen);
  BoardSquare? _selectedSquare;

  @override
  Widget build(BuildContext context) {
    final currentFen = FenCodec.write(_position);
    final analysisState = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      currentFen: currentFen,
      depth: 18,
      elapsedMs: 2450,
      nps: 658000,
      nodes: 1612100,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 18,
          scoreCp: 36,
          pv: const ['h2e2', 'h9g7', 'b0c2'],
          pvCn: const [
            '\u70ae\u4e8c\u5e73\u4e94',
            '\u9a6c8\u8fdb7',
            '\u9a6c\u4e8c\u8fdb\u4e09',
          ],
          arrows: const [],
          raw: 'info depth 18 multipv 1 score cp 36 pv h2e2 h9g7 b0c2',
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pikafish'),
        actions: [
          IconButton(
            tooltip: '\u8bbe\u7f6e',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: BoardView(
                  position: _position,
                  selectedSquare: _selectedSquare,
                  onSquareTap: _handleSquareTap,
                  onMoveRequested: _tryMove,
                  arrows: const [
                    BoardArrow(
                      from: BoardSquare(7, 7),
                      to: BoardSquare(4, 7),
                      rank: 1,
                    ),
                  ],
                  pieceBuilder: _buildPiece,
                ),
              ),
              AnalysisPanel(state: analysisState),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSquareTap(BoardSquare square) {
    final selected = _selectedSquare;
    final piece = _position.pieceAt(square.file, square.rank);

    if (selected == null) {
      if (_canSelect(piece)) {
        setState(() => _selectedSquare = square);
      }
      return;
    }

    if (selected == square) {
      setState(() => _selectedSquare = null);
      return;
    }

    if (_canSelect(piece)) {
      setState(() => _selectedSquare = square);
      return;
    }

    _tryMove(selected, square);
  }

  void _tryMove(BoardSquare from, BoardSquare to) {
    final piece = _position.pieceAt(from.file, from.rank);
    if (!_canSelect(piece) || !MoveRules.isLegalMove(_position, from, to)) {
      return;
    }

    setState(() {
      _position = _position.movePiece(from, to);
      _selectedSquare = null;
    });
  }

  bool _canSelect(Piece? piece) {
    if (piece == null) {
      return false;
    }

    return switch (_position.sideToMove) {
      SideToMove.red => piece.color == PieceColor.red,
      SideToMove.black => piece.color == PieceColor.black,
    };
  }

  static Widget _buildPiece(
    BuildContext context,
    Piece piece,
    BoardSquare square,
    double diameter,
  ) {
    final isRed = piece.color == PieceColor.red;
    final foreground = isRed
        ? const Color(0xFFB3261E)
        : const Color(0xFF222222);
    final border = isRed ? const Color(0xFFC95A4E) : const Color(0xFF4A4A4A);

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
            style: TextStyle(
              color: foreground,
              fontSize: diameter * 0.46,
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
