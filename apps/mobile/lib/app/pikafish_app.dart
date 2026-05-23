import 'package:flutter/material.dart';

import '../features/analysis/domain/analysis_state.dart';
import '../features/analysis/domain/move_line.dart';
import '../features/analysis/presentation/analysis_panel.dart';
import '../features/board/domain/fen_codec.dart';
import '../features/board/domain/piece.dart';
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

class _AnalysisHome extends StatelessWidget {
  const _AnalysisHome();

  static const _startingFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  @override
  Widget build(BuildContext context) {
    final position = FenCodec.parse(_startingFen);
    final analysisState = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      currentFen: _startingFen,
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
          pvCn: const ['炮二平五', '马8进7', '马二进三'],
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
            tooltip: '设置',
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
                  position: position,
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
