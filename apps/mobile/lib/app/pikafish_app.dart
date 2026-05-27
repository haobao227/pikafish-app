import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/protocol/messages.dart';
import '../core/protocol/ws_client.dart';
import '../features/analysis/application/analysis_controller.dart';
import '../features/analysis/domain/move_line.dart';
import '../features/analysis/domain/analysis_state.dart';
import '../features/analysis/presentation/analysis_panel.dart';
import '../features/analysis/presentation/analysis_toolbar.dart';
import '../features/board/domain/fen_codec.dart';
import '../features/board/domain/move_rules.dart';
import '../features/board/domain/piece.dart';
import '../features/board/domain/position_validator.dart';
import '../features/board/domain/position_state.dart';
import '../features/board/domain/square.dart';
import '../features/board/domain/uci_move.dart';
import '../features/board/presentation/board_painter.dart';
import '../features/board/presentation/board_view.dart';
import '../features/board/presentation/position_editor_screen.dart';
import '../features/diagnostics/presentation/connection_diagnostics_screen.dart';
import '../features/engine_play/domain/engine_play_settings.dart';
import '../features/engine_play/presentation/engine_settings_screen.dart';
import '../features/settings/application/settings_controller.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/presentation/analysis_settings_screen.dart';
import '../features/settings/presentation/other_settings_screen.dart';

class PikafishApp extends StatelessWidget {
  const PikafishApp({
    super.key,
    this.analysisClient,
    this.settingsController,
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
  final SettingsController? settingsController;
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
        settingsController: settingsController,
        serverUrl: serverUrl,
        accessKey: accessKey,
      ),
    );
  }
}

class _AnalysisHome extends StatefulWidget {
  const _AnalysisHome({
    required this.analysisClient,
    required this.settingsController,
    required this.serverUrl,
    required this.accessKey,
  });

  final AnalysisClient? analysisClient;
  final SettingsController? settingsController;
  final String serverUrl;
  final String accessKey;

  @override
  State<_AnalysisHome> createState() => _AnalysisHomeState();
}

class _AnalysisHomeState extends State<_AnalysisHome> {
  static const _startingFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late PositionState _position;
  late List<PositionState> _history;
  late final AnalysisController _analysisController;
  late AppSettings _settings;
  BoardSquare? _selectedSquare;
  var _historyIndex = 0;
  var _boardFlipped = false;
  var _variationCursor = 1;
  EnginePlaySide? _enginePlaySide;
  late EnginePlaySettings _enginePlaySettings;
  String? _lastEngineMoveFen;

  @override
  void initState() {
    super.initState();
    _position = FenCodec.parse(_startingFen);
    _history = [_position];
    _settings = _effectiveSettings(widget.settingsController?.settings);
    _enginePlaySettings = _settings.enginePlaySettings;
    _analysisController = AnalysisController(client: widget.analysisClient);
    _analysisController.setMultipv(_settings.multipv);
    _analysisController.addListener(_handleAnalysisChanged);
    widget.settingsController?.addListener(_handleSettingsChanged);
  }

  @override
  void dispose() {
    widget.settingsController?.removeListener(_handleSettingsChanged);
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
        toolbarHeight: 48,
        titleSpacing: 4,
        title: AnalysisToolbar(
          analysisEnabled: analysisState.enabled,
          isConnecting: isConnecting,
          canGoBack: _historyIndex > 0,
          canGoForward: _historyIndex < _history.length - 1,
          boardFlipped: _boardFlipped,
          enginePlaySide: _enginePlaySide,
          onMenuAction: _handleToolbarMenuAction,
          onResetPosition: _resetPosition,
          onEnginePlaySideChanged: _setEnginePlaySide,
          onToggleAnalysis: _toggleAnalysis,
          onPrevious: _goToPreviousPosition,
          onNext: _goToNextPosition,
          onQuickMove: _applyQuickMove,
          onVariationMove: _applyVariationMove,
          onToggleBoardSide: _toggleBoardSide,
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useSideBySide =
                constraints.maxWidth >= 700 &&
                constraints.maxWidth > constraints.maxHeight;
            final compactPanel = useSideBySide || constraints.maxWidth <= 520;
            final board = BoardView(
              position: _position,
              flipped: _boardFlipped,
              selectedSquare: _selectedSquare,
              onSquareTap: _handleSquareTap,
              onMoveRequested: _tryMove,
              arrows: _analysisArrows(analysisState),
            );
            final panel = AnalysisPanel(
              state: analysisState,
              compact: compactPanel,
            );

            if (useSideBySide) {
              return _SideBySideAnalysisLayout(
                constraints: constraints,
                board: board,
                panel: panel,
              );
            }

            return _StackedAnalysisLayout(board: board, panel: panel);
          },
        ),
      ),
    );
  }

  void _handleAnalysisChanged() {
    if (!mounted) {
      return;
    }

    if (_applyEngineMoveIfReady(_analysisController.state)) {
      return;
    }

    setState(() {});
  }

  void _handleSettingsChanged() {
    _applySettings(widget.settingsController!.settings);
  }

  AppSettings _effectiveSettings(AppSettings? settings) {
    return AppSettings(
      serverUrl: settings?.serverUrl ?? widget.serverUrl,
      accessKey: settings == null || settings.accessKey.isEmpty
          ? widget.accessKey
          : settings.accessKey,
      multipv: settings?.multipv ?? const AppSettings.defaults().multipv,
      engineThreads:
          settings?.engineThreads ?? const AppSettings.defaults().engineThreads,
      engineHashMb:
          settings?.engineHashMb ?? const AppSettings.defaults().engineHashMb,
      arrowColorValues:
          settings?.arrowColorValues ??
          const AppSettings.defaults().arrowColorValues,
      enginePlaySettings:
          settings?.enginePlaySettings ??
          const AppSettings.defaults().enginePlaySettings,
    );
  }

  void _applySettings(AppSettings settings) {
    final nextSettings = _effectiveSettings(settings);
    final nextMultipv = nextSettings.multipv;
    setState(() {
      _settings = nextSettings;
      _enginePlaySettings = nextSettings.enginePlaySettings;
    });
    if (_analysisController.state.multipv != nextMultipv) {
      _analysisController.setMultipv(nextMultipv);
    }
  }

  void _handleToolbarMenuAction(AnalysisToolbarMenuAction action) {
    switch (action) {
      case AnalysisToolbarMenuAction.connectionSettings:
        _openSettings();
        break;
      case AnalysisToolbarMenuAction.connectionDiagnostics:
        _openConnectionDiagnostics();
        break;
      case AnalysisToolbarMenuAction.settingsMenu:
        _openSettingsSubmenu();
        break;
      case AnalysisToolbarMenuAction.engineSettings:
        _openEngineSettings();
        break;
      case AnalysisToolbarMenuAction.otherSettings:
        _openOtherSettings();
        break;
      case AnalysisToolbarMenuAction.editPosition:
        _openPositionEditor();
        break;
      case AnalysisToolbarMenuAction.resetPosition:
        _resetPosition();
        break;
    }
  }

  Future<void> _openSettingsSubmenu() async {
    final action = await showModalBottomSheet<AnalysisToolbarMenuAction>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                enabled: false,
                leading: Icon(Icons.memory_outlined),
                title: Text('\u5f15\u64ce\u7ba1\u7406'),
              ),
              ListTile(
                leading: const Icon(Icons.tune_outlined),
                title: const Text('\u5f15\u64ce\u8bbe\u7f6e'),
                onTap: () {
                  Navigator.of(
                    context,
                  ).pop(AnalysisToolbarMenuAction.engineSettings);
                },
              ),
              const ListTile(
                enabled: false,
                leading: Icon(Icons.menu_book_outlined),
                title: Text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'),
              ),
              ListTile(
                leading: const Icon(Icons.more_horiz),
                title: const Text('\u5176\u4ed6\u8bbe\u7f6e'),
                onTap: () {
                  Navigator.of(
                    context,
                  ).pop(AnalysisToolbarMenuAction.otherSettings);
                },
              ),
              const ListTile(
                enabled: false,
                leading: Icon(Icons.phone_android_outlined),
                title: Text('\u624b\u673a\u6743\u9650\u8bbe\u7f6e'),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted || action == null) {
      return;
    }

    _handleToolbarMenuAction(action);
  }

  void _setEnginePlaySide(EnginePlaySide side) {
    setState(() {
      _enginePlaySide = _enginePlaySide == side ? null : side;
      _lastEngineMoveFen = null;
    });
    unawaited(_ensureEngineAnalysis());
  }

  void _toggleBoardSide() {
    setState(() {
      _boardFlipped = !_boardFlipped;
    });
  }

  void _resetPosition() {
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
    }

    final startingPosition = FenCodec.parse(_startingFen);
    setState(() {
      _position = startingPosition;
      _history = [startingPosition];
      _historyIndex = 0;
      _selectedSquare = null;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
    });
    unawaited(_ensureEngineAnalysis());
  }

  Future<void> _toggleAnalysis() async {
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
      return;
    }

    await _startAnalysis();
  }

  Future<void> _openSettings() async {
    final edited = await Navigator.of(context).push<AppSettings>(
      MaterialPageRoute(
        builder: (context) =>
            AnalysisSettingsScreen(initialSettings: _settings),
      ),
    );

    if (!mounted || edited == null) {
      return;
    }

    final controller = widget.settingsController;
    if (controller == null) {
      _applySettings(edited);
      return;
    }

    await controller.save(edited);
  }

  Future<void> _openConnectionDiagnostics() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            ConnectionDiagnosticsScreen(initialSettings: _settings),
      ),
    );
  }

  Future<void> _openEngineSettings() async {
    final edited = await Navigator.of(context).push<EnginePlaySettings>(
      MaterialPageRoute(
        builder: (context) =>
            EngineSettingsScreen(initialSettings: _enginePlaySettings),
      ),
    );

    if (!mounted || edited == null) {
      return;
    }

    final nextSettings = _settings.copyWith(enginePlaySettings: edited);
    final controller = widget.settingsController;
    if (controller == null) {
      _applySettings(nextSettings);
      return;
    }

    await controller.save(nextSettings);
  }

  Future<void> _openOtherSettings() async {
    final edited = await Navigator.of(context).push<AppSettings>(
      MaterialPageRoute(
        builder: (context) => OtherSettingsScreen(initialSettings: _settings),
      ),
    );

    if (!mounted || edited == null) {
      return;
    }

    final controller = widget.settingsController;
    if (controller == null) {
      _applySettings(edited);
      return;
    }

    await controller.save(edited);
  }

  Future<void> _openPositionEditor() async {
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
    }

    final edited = await Navigator.of(context).push<PositionState>(
      MaterialPageRoute(
        builder: (context) => PositionEditorScreen(initialPosition: _position),
      ),
    );

    if (!mounted || edited == null) {
      return;
    }

    _recordPosition(edited, updateAnalysis: false);
  }

  void _handleSquareTap(BoardSquare square) {
    final selected = _selectedSquare;
    final piece = _position.pieceAt(square.file, square.rank);

    if (selected == null) {
      if (_canSelect(piece, allowEngineSide: false)) {
        setState(() => _selectedSquare = square);
      }
      return;
    }

    if (selected == square) {
      setState(() => _selectedSquare = null);
      return;
    }

    if (_canSelect(piece, allowEngineSide: false)) {
      setState(() => _selectedSquare = square);
      return;
    }

    _tryMove(selected, square);
  }

  void _tryMove(BoardSquare from, BoardSquare to) {
    final piece = _position.pieceAt(from.file, from.rank);
    if (!_canSelect(piece, allowEngineSide: false) ||
        !MoveRules.isLegalMove(_position, from, to)) {
      return;
    }

    final nextPosition = _position.movePiece(from, to);
    _recordPosition(nextPosition);
  }

  void _goToPreviousPosition() {
    _goToHistoryIndex(_historyIndex - 1);
  }

  void _goToNextPosition() {
    _goToHistoryIndex(_historyIndex + 1);
  }

  void _goToHistoryIndex(int index) {
    if (index < 0 || index >= _history.length) {
      return;
    }

    final nextPosition = _history[index];
    final nextFen = FenCodec.write(nextPosition);
    setState(() {
      _position = nextPosition;
      _historyIndex = index;
      _selectedSquare = null;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
    });

    if (_analysisController.state.enabled) {
      _analysisController.updatePosition(nextFen);
    }
    unawaited(_ensureEngineAnalysis());
  }

  void _recordPosition(
    PositionState nextPosition, {
    bool updateAnalysis = true,
  }) {
    final nextFen = FenCodec.write(nextPosition);
    final currentFen = FenCodec.write(_history[_historyIndex]);
    setState(() {
      _position = nextPosition;
      _selectedSquare = null;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
      if (nextFen != currentFen) {
        _history = [
          for (var index = 0; index <= _historyIndex; index += 1)
            _history[index],
          nextPosition,
        ];
        _historyIndex = _history.length - 1;
      }
    });

    if (updateAnalysis && _analysisController.state.enabled) {
      _analysisController.updatePosition(nextFen);
    }
    if (updateAnalysis) {
      unawaited(_ensureEngineAnalysis());
    }
  }

  void _applyQuickMove() {
    _applyCandidateMove(0);
  }

  void _applyVariationMove() {
    final lines = _candidateLines();
    if (lines.length <= 1) {
      _showAnalysisError('\u6682\u65e0\u53ef\u7528\u53d8\u62db');
      return;
    }

    final index = _variationCursor.clamp(1, lines.length - 1);
    _variationCursor = index + 1 >= lines.length ? 1 : index + 1;
    _applyCandidateMove(index);
  }

  List<MoveLine> _candidateLines() {
    return List<MoveLine>.of(_analysisController.state.lines)
      ..sort((first, second) => first.multipv.compareTo(second.multipv));
  }

  void _applyCandidateMove(int index) {
    final lines = _candidateLines();
    if (index < 0 || index >= lines.length || lines[index].pv.isEmpty) {
      _showAnalysisError('\u6682\u65e0\u53ef\u7528\u62db\u6cd5');
      return;
    }

    final uci = lines[index].pv.first;
    try {
      final move = UciMove.parse(uci);
      final piece = _position.pieceAt(move.from.file, move.from.rank);
      if (!_canSelect(piece, allowEngineSide: true) ||
          !MoveRules.isLegalMove(_position, move.from, move.to)) {
        _showAnalysisError(
          '\u5f53\u524d\u5019\u9009\u62db\u4e0d\u9002\u7528\u4e8e\u5c40\u9762',
        );
        return;
      }
      _recordPosition(_position.movePiece(move.from, move.to));
    } on FormatException {
      _showAnalysisError('\u5019\u9009\u62db\u683c\u5f0f\u9519\u8bef');
    }
  }

  void _showAnalysisError(String message) {
    _analysisController.handleServerMessage(AnalysisError(message: message));
  }

  bool _applyEngineMoveIfReady(AnalysisState state) {
    if (!_isEngineTurn || !state.enabled || state.lines.isEmpty) {
      return false;
    }

    final currentFen = FenCodec.write(_position);
    if (state.currentFen != currentFen || _lastEngineMoveFen == currentFen) {
      return false;
    }

    final moveDelayMs = _enginePlaySettings.minimumMoveDelay.inMilliseconds;
    if (moveDelayMs > 0 && (state.elapsedMs ?? 0) < moveDelayMs) {
      return false;
    }

    final bestLine = _bestEngineLine(state.lines);
    if (bestLine == null || bestLine.pv.isEmpty) {
      return false;
    }

    final applied = _applyCandidateUciMove(
      bestLine.pv.first,
      allowEngineSide: true,
    );
    if (applied) {
      _lastEngineMoveFen = currentFen;
    }
    return applied;
  }

  MoveLine? _bestEngineLine(List<MoveLine> lines) {
    final sorted = List<MoveLine>.of(lines)
      ..sort((first, second) => first.multipv.compareTo(second.multipv));
    for (final line in sorted) {
      if (line.multipv == 1) {
        return line;
      }
    }
    return sorted.isEmpty ? null : sorted.first;
  }

  bool _applyCandidateUciMove(String uci, {required bool allowEngineSide}) {
    try {
      final move = UciMove.parse(uci);
      final piece = _position.pieceAt(move.from.file, move.from.rank);
      if (!_canSelect(piece, allowEngineSide: allowEngineSide) ||
          !MoveRules.isLegalMove(_position, move.from, move.to)) {
        return false;
      }
      _recordPosition(_position.movePiece(move.from, move.to));
      return true;
    } on FormatException {
      return false;
    }
  }

  Future<void> _ensureEngineAnalysis() async {
    if (!_isEngineTurn) {
      return;
    }

    final fen = FenCodec.write(_position);
    if (_analysisController.state.enabled) {
      if (_analysisController.state.currentFen != fen) {
        _analysisController.updatePosition(fen);
      }
      return;
    }

    await _startAnalysis();
  }

  Future<void> _startAnalysis() async {
    final fen = FenCodec.write(_position);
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

    final uri = Uri.tryParse(_settings.serverUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      _analysisController.handleServerMessage(
        const AnalysisError(
          message: '\u670d\u52a1\u5668\u5730\u5740\u4e0d\u5408\u6cd5',
        ),
      );
      return;
    }

    try {
      await _analysisController.connect(uri, accessKey: _settings.accessKey);
      if (!mounted) {
        return;
      }
      _analysisController.startAnalysis(fen);
    } on Object {
      // The controller has already surfaced the connection error in its state.
    }
  }

  bool get _isEngineTurn {
    return _enginePlaySide?.sideToMove == _position.sideToMove;
  }

  bool _canSelect(Piece? piece, {required bool allowEngineSide}) {
    if (piece == null) {
      return false;
    }

    if (!allowEngineSide && piece.color == _enginePlaySide?.pieceColor) {
      return false;
    }

    return switch (_position.sideToMove) {
      SideToMove.red => piece.color == PieceColor.red,
      SideToMove.black => piece.color == PieceColor.black,
    };
  }

  List<BoardArrow> _analysisArrows(AnalysisState state) {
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
              color: _arrowColorForRank(arrow.rank, arrow.color),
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
            BoardArrow(
              from: move.from,
              to: move.to,
              rank: line.multipv,
              color: _arrowColorForRank(line.multipv, null),
            ),
          );
        } on FormatException {
          // Ignore malformed fallback PV moves.
        }
      }
    }
    return boardArrows;
  }

  Color _arrowColorForRank(int rank, String? fallbackValue) {
    if (rank >= 1 && rank <= 3) {
      return Color(_settings.arrowColorValueForRank(rank));
    }
    return _arrowColor(fallbackValue);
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

class _StackedAnalysisLayout extends StatelessWidget {
  const _StackedAnalysisLayout({required this.board, required this.panel});

  final Widget board;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
            child: board,
          ),
          panel,
        ],
      ),
    );
  }
}

class _SideBySideAnalysisLayout extends StatelessWidget {
  const _SideBySideAnalysisLayout({
    required this.constraints,
    required this.board,
    required this.panel,
  });

  final BoxConstraints constraints;
  final Widget board;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    final availableHeight = math.max(0.0, constraints.maxHeight - 16);
    final boardWidth = math.min(
      availableHeight * XiangqiBoardLayout.boardAspectRatio,
      constraints.maxWidth * 0.48,
    );

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: boardWidth, child: board),
          const SizedBox(width: 12),
          Expanded(child: SingleChildScrollView(child: panel)),
        ],
      ),
    );
  }
}
