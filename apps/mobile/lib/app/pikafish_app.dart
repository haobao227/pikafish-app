import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/protocol/messages.dart';
import '../core/protocol/ws_client.dart';
import '../features/analysis/application/analysis_controller.dart';
import '../features/analysis/data/local_analysis_client.dart';
import '../features/analysis/data/local_engine_runtime.dart';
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
import '../features/diagnostics/presentation/local_engine_diagnostics_screen.dart';
import '../features/engine_play/domain/engine_play_settings.dart';
import '../features/engine_play/presentation/engine_settings_screen.dart';
import '../features/settings/application/settings_controller.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/presentation/analysis_settings_screen.dart';
import '../features/settings/presentation/other_settings_screen.dart';

enum _PhotoRecognitionSource { camera, gallery }

typedef LocalAnalysisClientFactory =
    AnalysisClient Function(AppSettings settings);

class PikafishApp extends StatelessWidget {
  const PikafishApp({
    super.key,
    this.analysisClient,
    this.localAnalysisClientFactory,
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
  final LocalAnalysisClientFactory? localAnalysisClientFactory;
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
        localAnalysisClientFactory: localAnalysisClientFactory,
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
    required this.localAnalysisClientFactory,
    required this.settingsController,
    required this.serverUrl,
    required this.accessKey,
  });

  final AnalysisClient? analysisClient;
  final LocalAnalysisClientFactory? localAnalysisClientFactory;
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
  BoardSquare? _lastMoveFromSquare;
  BoardSquare? _lastMoveSquare;
  var _historyIndex = 0;
  var _boardFlipped = false;
  var _variationCursor = 1;
  EnginePlaySide? _enginePlaySide;
  late EnginePlaySettings _enginePlaySettings;
  late AnalysisSource _activeAnalysisSource;
  String? _lastEngineMoveFen;
  var _showLocalFallbackAction = false;

  @override
  void initState() {
    super.initState();
    _position = FenCodec.parse(_startingFen);
    _history = [_position];
    _settings = _effectiveSettings(widget.settingsController?.settings);
    _enginePlaySettings = _settings.enginePlaySettings;
    _activeAnalysisSource = AnalysisSource.online;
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
          boardThemeId: _settings.boardThemeId,
          enginePlaySide: _enginePlaySide,
          onMenuAction: _handleToolbarMenuAction,
          onBoardThemeSelected: _setBoardTheme,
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
              boardThemeId: _settings.boardThemeId,
              flipped: _boardFlipped,
              selectedSquare: _selectedSquare,
              lastMoveFromSquare: _lastMoveFromSquare,
              lastMoveSquare: _lastMoveSquare,
              onSquareTap: _handleSquareTap,
              onMoveRequested: _tryMove,
              arrows: _analysisArrows(analysisState),
            );
            final panel = _analysisPanel(analysisState, compactPanel);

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

  Widget _analysisPanel(AnalysisState analysisState, bool compactPanel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_showLocalFallbackAction)
          _LocalEngineFallbackBanner(
            onSwitchToLocal: () {
              unawaited(_switchToLocalEngineAndRestartAnalysis());
            },
          ),
        AnalysisPanel(state: analysisState, compact: compactPanel),
      ],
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
      analysisSource:
          settings?.analysisSource ??
          const AppSettings.defaults().analysisSource,
      localMoveTimeSeconds:
          settings?.localMoveTimeSeconds ??
          const AppSettings.defaults().localMoveTimeSeconds,
      localMaxDepth:
          settings?.localMaxDepth ?? const AppSettings.defaults().localMaxDepth,
      localPonder:
          settings?.localPonder ?? const AppSettings.defaults().localPonder,
      boardThemeId:
          settings?.boardThemeId ?? const AppSettings.defaults().boardThemeId,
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
      case AnalysisToolbarMenuAction.photoRecognition:
        _openPhotoRecognition();
        break;
      case AnalysisToolbarMenuAction.settingsMenu:
        _openSettingsSubmenu();
        break;
      case AnalysisToolbarMenuAction.engineSettings:
        _openEngineSettings();
        break;
      case AnalysisToolbarMenuAction.localEngineDiagnostics:
        _openLocalEngineDiagnostics();
        break;
      case AnalysisToolbarMenuAction.otherSettings:
        _openOtherSettings();
        break;
      case AnalysisToolbarMenuAction.editPosition:
        _openPositionEditor();
        break;
      case AnalysisToolbarMenuAction.toolbarResetPosition:
        _resetPosition();
        break;
      case AnalysisToolbarMenuAction.toolbarEnginePlayRed:
        _setEnginePlaySide(EnginePlaySide.red);
        break;
      case AnalysisToolbarMenuAction.toolbarEnginePlayBlack:
        _setEnginePlaySide(EnginePlaySide.black);
        break;
      case AnalysisToolbarMenuAction.toolbarToggleAnalysis:
        _toggleAnalysis();
        break;
      case AnalysisToolbarMenuAction.toolbarPrevious:
        _goToPreviousPosition();
        break;
      case AnalysisToolbarMenuAction.toolbarNext:
        _goToNextPosition();
        break;
      case AnalysisToolbarMenuAction.toolbarQuickMove:
        _applyQuickMove();
        break;
      case AnalysisToolbarMenuAction.toolbarVariationMove:
        _applyVariationMove();
        break;
      case AnalysisToolbarMenuAction.toolbarToggleBoardSide:
        _toggleBoardSide();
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
              ListTile(
                leading: const Icon(Icons.memory_outlined),
                title: const Text('\u5f15\u64ce\u5207\u6362'),
                onTap: () {
                  Navigator.of(
                    context,
                  ).pop(AnalysisToolbarMenuAction.engineSettings);
                },
              ),
              ListTile(
                leading: const Icon(Icons.health_and_safety_outlined),
                title: const Text('\u672c\u5730\u5f15\u64ce\u8bca\u65ad'),
                onTap: () {
                  Navigator.of(
                    context,
                  ).pop(AnalysisToolbarMenuAction.localEngineDiagnostics);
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

  Future<void> _setBoardTheme(String themeId) async {
    final nextSettings = _settings.copyWith(boardThemeId: themeId);
    final controller = widget.settingsController;
    if (controller == null) {
      _applySettings(nextSettings);
      return;
    }

    await controller.save(nextSettings);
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
      _lastMoveFromSquare = null;
      _lastMoveSquare = null;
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

  Future<void> _openPhotoRecognition() async {
    final source = await showDialog<_PhotoRecognitionSource>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('\u8bf7\u9009\u62e9'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RecognitionChoiceButton(
                label: '\u62cd\u7167',
                onPressed: () =>
                    Navigator.of(context).pop(_PhotoRecognitionSource.camera),
              ),
              const SizedBox(height: 16),
              _RecognitionChoiceButton(
                label: '\u56fe\u5e93\u9009\u62e9',
                onPressed: () =>
                    Navigator.of(context).pop(_PhotoRecognitionSource.gallery),
              ),
              const SizedBox(height: 16),
              _RecognitionChoiceButton(
                label: '\u53d6\u6d88',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted || source == null) {
      return;
    }

    await _showRecognitionProgress();
    if (!mounted) {
      return;
    }

    await _openPositionEditor();
  }

  Future<void> _showRecognitionProgress() async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return const AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '\u6b63\u5728\u5206\u6790\u8bf7\u7a0d\u7b49\u51e0\u79d2',
                style: TextStyle(fontSize: 20),
              ),
              SizedBox(height: 24),
              Text(
                '* \u5206\u6790\u5b8c\u6210\u540e,\u8bf7\u624b\u5de5\u4fee\u6539\u8bc6\u522b\u9519\u8bef\u7684\u68cb\u5b50,\u5e76\u9009\u62e9\u7ea2\u9ed1\u54ea\u4e00\u65b9\u5148\u884c.\n'
                '* \u70b9\u51fb\u4fdd\u5b58\u6309\u94ae\u53ef\u4ee5\u5c06\u8bc6\u522b\u7684\u5c40\u9762\u5e26\u5165\u5230\u4e3b\u754c\u9762.',
                style: TextStyle(height: 1.35),
              ),
            ],
          ),
        );
      },
    );

    // TODO: Replace this placeholder delay with camera/gallery image capture
    // and the real board-recognition pipeline.
    await Future<void>.delayed(const Duration(milliseconds: 700));

    if (!mounted) {
      return;
    }

    Navigator.of(context, rootNavigator: true).pop();
  }

  Future<void> _openEngineSettings() async {
    final edited = await Navigator.of(context).push<AppSettings>(
      MaterialPageRoute(
        builder: (context) => EngineSettingsScreen(initialSettings: _settings),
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

  Future<void> _openLocalEngineDiagnostics() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            LocalEngineDiagnosticsScreen(initialSettings: _settings),
      ),
    );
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
        builder: (context) => PositionEditorScreen(
          initialPosition: _position,
          boardThemeId: _settings.boardThemeId,
        ),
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
    _recordPosition(nextPosition, lastMoveFromSquare: from, lastMoveSquare: to);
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
      _lastMoveFromSquare = null;
      _lastMoveSquare = null;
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
    BoardSquare? lastMoveFromSquare,
    BoardSquare? lastMoveSquare,
  }) {
    final nextFen = FenCodec.write(nextPosition);
    final currentFen = FenCodec.write(_history[_historyIndex]);
    setState(() {
      _position = nextPosition;
      _selectedSquare = null;
      _lastMoveFromSquare = lastMoveFromSquare;
      _lastMoveSquare = lastMoveSquare;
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
      _recordPosition(
        _position.movePiece(move.from, move.to),
        lastMoveFromSquare: move.from,
        lastMoveSquare: move.to,
      );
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
      _recordPosition(
        _position.movePiece(move.from, move.to),
        lastMoveFromSquare: move.from,
        lastMoveSquare: move.to,
      );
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

    try {
      if (_settings.analysisSource == AnalysisSource.local) {
        await _useAnalysisSource(AnalysisSource.local, force: true);
        await _analysisController.connect(
          Uri.parse('local://pikafish'),
          accessKey: '',
        );
      } else {
        final uri = Uri.tryParse(_settings.serverUrl);
        if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
          _analysisController.handleServerMessage(
            const AnalysisError(
              message: '\u670d\u52a1\u5668\u5730\u5740\u4e0d\u5408\u6cd5',
            ),
          );
          return;
        }

        await _useAnalysisSource(AnalysisSource.online);
        await _analysisController.connect(uri, accessKey: _settings.accessKey);
      }
      if (!mounted) {
        return;
      }
      _analysisController.startAnalysis(fen);
    } on Object catch (error) {
      final failedSource = _settings.analysisSource;
      _analysisController.handleServerMessage(
        AnalysisError(
          code: failedSource == AnalysisSource.local
              ? 'LOCAL_ENGINE_START_FAILED'
              : 'REMOTE_ENGINE_CONNECT_FAILED',
          message: failedSource == AnalysisSource.local
              ? '\u672c\u5730\u5f15\u64ce\u542f\u52a8\u5931\u8d25\uff1a$error'
              : error.toString(),
          retryable: true,
        ),
      );
      if (failedSource == AnalysisSource.online && mounted) {
        setState(() => _showLocalFallbackAction = true);
        _showLocalFallbackSnackBar();
      }
    }
  }

  void _showLocalFallbackSnackBar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('\u7ebf\u4e0a\u5f15\u64ce\u8fde\u63a5\u5931\u8d25'),
        action: SnackBarAction(
          label: '\u5207\u5230\u672c\u5730\u5f15\u64ce',
          onPressed: () {
            unawaited(_switchToLocalEngineAndRestartAnalysis());
          },
        ),
      ),
    );
  }

  Future<void> _switchToLocalEngineAndRestartAnalysis() async {
    setState(() => _showLocalFallbackAction = false);
    final nextSettings = _settings.copyWith(
      analysisSource: AnalysisSource.local,
    );
    final controller = widget.settingsController;
    if (controller == null) {
      _applySettings(nextSettings);
    } else {
      await controller.save(nextSettings);
    }
    if (!mounted) {
      return;
    }
    await _startAnalysis();
  }

  Future<void> _useAnalysisSource(
    AnalysisSource source, {
    bool force = false,
  }) async {
    if (!force && _activeAnalysisSource == source) {
      return;
    }

    await _analysisController.useClient(_createAnalysisClient(source));
    _activeAnalysisSource = source;
  }

  AnalysisClient _createAnalysisClient(AnalysisSource source) {
    if (source == AnalysisSource.online) {
      return widget.analysisClient ?? AnalysisWsClient();
    }

    final factory = widget.localAnalysisClientFactory;
    if (factory != null) {
      return factory(_settings);
    }

    return LocalAnalysisClient(
      runtime: AssetLocalEngineRuntime(),
      settings: LocalEngineAnalysisSettings(
        threads: _settings.engineThreads,
        hashMb: _settings.engineHashMb,
        moveTimeSeconds: _settings.localMoveTimeSeconds,
        maxDepth: _settings.localMaxDepth,
        ponder: _settings.localPonder,
      ),
    );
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
    final bestLine = _bestEngineLine(state.lines);
    if (bestLine == null) {
      return boardArrows;
    }

    for (var index = 0; index < bestLine.pv.length && index < 2; index += 1) {
      try {
        final move = UciMove.parse(bestLine.pv[index]);
        boardArrows.add(
          BoardArrow(
            from: move.from,
            to: move.to,
            rank: index + 1,
            color: Color(_arrowColorValueForPly(index)),
          ),
        );
      } on FormatException {
        // Ignore malformed PV moves from the server.
      }
    }
    return boardArrows;
  }

  int _arrowColorValueForPly(int plyIndex) {
    return plyIndex.isEven
        ? _settings.ownArrowColorValue
        : _settings.opponentArrowColorValue;
  }
}

class _RecognitionChoiceButton extends StatelessWidget {
  const _RecognitionChoiceButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(260, 88),
        textStyle: Theme.of(context).textTheme.headlineMedium,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class _LocalEngineFallbackBanner extends StatelessWidget {
  const _LocalEngineFallbackBanner({required this.onSwitchToLocal});

  final VoidCallback onSwitchToLocal;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.errorContainer.withValues(alpha: 0.45),
          border: Border.all(color: colorScheme.error.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: colorScheme.error),
              const SizedBox(width: 8),
              const Expanded(child: Text('线上引擎连接失败')),
              TextButton(
                key: const ValueKey('local_engine_fallback_action'),
                onPressed: onSwitchToLocal,
                child: const Text('切到本地引擎'),
              ),
            ],
          ),
        ),
      ),
    );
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
