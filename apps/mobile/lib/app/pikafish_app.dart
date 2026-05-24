import 'package:flutter/material.dart';

import '../core/protocol/messages.dart';
import '../core/protocol/ws_client.dart';
import '../features/analysis/application/analysis_controller.dart';
import '../features/analysis/domain/analysis_state.dart';
import '../features/analysis/presentation/analysis_panel.dart';
import '../features/board/domain/fen_codec.dart';
import '../features/board/domain/move_rules.dart';
import '../features/board/domain/piece.dart';
import '../features/board/domain/position_validator.dart';
import '../features/board/domain/position_state.dart';
import '../features/board/domain/square.dart';
import '../features/board/domain/uci_move.dart';
import '../features/board/presentation/board_painter.dart';
import '../features/board/presentation/board_view.dart';

class PikafishApp extends StatelessWidget {
  const PikafishApp({
    super.key,
    this.analysisClient,
    this.serverUrl = const String.fromEnvironment(
      'PIKAFISH_SERVER_URL',
      defaultValue: 'ws://10.0.2.2:8787',
    ),
    this.accessKey = const String.fromEnvironment(
      'PIKAFISH_ACCESS_KEY',
      defaultValue: 'local-test-key',
    ),
  });

  final AnalysisClient? analysisClient;
  final String serverUrl;
  final String accessKey;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pikafish Analysis',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5A4)),
        useMaterial3: true,
      ),
      home: _AnalysisHome(
        analysisClient: analysisClient,
        serverUrl: serverUrl,
        accessKey: accessKey,
      ),
    );
  }
}

class _AnalysisHome extends StatefulWidget {
  const _AnalysisHome({
    required this.analysisClient,
    required this.serverUrl,
    required this.accessKey,
  });

  final AnalysisClient? analysisClient;
  final String serverUrl;
  final String accessKey;

  @override
  State<_AnalysisHome> createState() => _AnalysisHomeState();
}

class _AnalysisHomeState extends State<_AnalysisHome> {
  static const _startingFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late PositionState _position = FenCodec.parse(_startingFen);
  late final AnalysisController _analysisController;
  BoardSquare? _selectedSquare;

  @override
  void initState() {
    super.initState();
    _analysisController = AnalysisController(client: widget.analysisClient)
      ..addListener(_handleAnalysisChanged);
  }

  @override
  void dispose() {
    _analysisController.removeListener(_handleAnalysisChanged);
    _analysisController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final analysisState = _analysisController.state;
    final isConnecting =
        analysisState.connection == AnalysisConnectionState.connecting;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pikafish'),
        actions: [
          IconButton(
            tooltip: analysisState.enabled
                ? '\u505c\u6b62\u5206\u6790'
                : '\u5f00\u59cb\u5206\u6790',
            icon: Icon(
              analysisState.enabled
                  ? Icons.stop_circle_outlined
                  : Icons.flash_on_outlined,
            ),
            onPressed: isConnecting ? null : _toggleAnalysis,
          ),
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
                  arrows: _analysisArrows(analysisState),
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

  void _handleAnalysisChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _toggleAnalysis() async {
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
      return;
    }

    final validation = PositionValidator.validate(_position);
    if (!validation.isValid) {
      _analysisController.handleServerMessage(
        AnalysisError(
          message:
              '\u5c40\u9762\u4e0d\u5408\u6cd5\uff1a${validation.errors.join(', ')}',
        ),
      );
      return;
    }

    final uri = Uri.tryParse(widget.serverUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      _analysisController.handleServerMessage(
        const AnalysisError(
          message: '\u670d\u52a1\u5668\u5730\u5740\u4e0d\u5408\u6cd5',
        ),
      );
      return;
    }

    try {
      await _analysisController.connect(uri, accessKey: widget.accessKey);
      if (!mounted) {
        return;
      }
      _analysisController.startAnalysis(FenCodec.write(_position));
    } on Object {
      // The controller has already surfaced the connection error in its state.
    }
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

    final nextPosition = _position.movePiece(from, to);
    setState(() {
      _position = nextPosition;
      _selectedSquare = null;
    });

    if (_analysisController.state.enabled) {
      _analysisController.updatePosition(FenCodec.write(nextPosition));
    }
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

  static List<BoardArrow> _analysisArrows(AnalysisState state) {
    final boardArrows = <BoardArrow>[];
    for (final line in state.lines) {
      for (final arrow in line.arrows) {
        try {
          final move = UciMove.parse('${arrow.from}${arrow.to}');
          boardArrows.add(
            BoardArrow(
              from: move.from,
              to: move.to,
              rank: arrow.rank,
              color: _arrowColor(arrow.color),
            ),
          );
        } on FormatException {
          // Ignore malformed debug arrows from the server.
        }
      }

      if (line.arrows.isEmpty && line.pv.isNotEmpty) {
        try {
          final move = UciMove.parse(line.pv.first);
          boardArrows.add(
            BoardArrow(from: move.from, to: move.to, rank: line.multipv),
          );
        } on FormatException {
          // Ignore malformed fallback PV moves.
        }
      }
    }
    return boardArrows;
  }

  static Color _arrowColor(String? value) {
    if (value == null) {
      return const Color(0xAA2E7D32);
    }

    final hex = value.startsWith('#') ? value.substring(1) : value;
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) {
      return const Color(0xAA2E7D32);
    }
    return switch (hex.length) {
      6 => Color(0xAA000000 | parsed),
      8 => Color(parsed),
      _ => const Color(0xAA2E7D32),
    };
  }
}
