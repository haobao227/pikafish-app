import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/protocol/messages.dart';
import '../core/protocol/ws_client.dart';
import '../features/analysis/application/analysis_controller.dart';
import '../features/analysis/data/local_analysis_client.dart';
import '../features/analysis/data/local_engine_runtime.dart';
import '../features/analysis/domain/analysis_score.dart';
import '../features/analysis/domain/move_line.dart';
import '../features/analysis/domain/analysis_state.dart';
import '../features/analysis/presentation/analysis_panel.dart';
import '../features/analysis/presentation/analysis_toolbar.dart';
import '../features/app_update/application/app_update_controller.dart';
import '../features/app_update/data/app_update_repository.dart';
import '../features/app_update/presentation/app_update_dialog.dart';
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
import '../features/common/presentation/app_ui.dart';
import '../features/diagnostics/presentation/connection_diagnostics_screen.dart';
import '../features/diagnostics/presentation/local_engine_diagnostics_screen.dart';
import '../features/engine_play/domain/engine_play_settings.dart';
import '../features/engine_play/presentation/engine_settings_screen.dart';
import '../features/game_record/application/game_record_controller.dart';
import '../features/game_record/data/clipboard_record_codec.dart';
import '../features/game_record/data/game_record_repository.dart';
import '../features/game_record/data/http_online_record_repository.dart';
import '../features/game_record/data/online_record_repository.dart';
import '../features/game_record/domain/game_record_tree.dart';
import '../features/game_record/domain/record_collection.dart';
import '../features/game_record/export/game_animation_exporter.dart';
import '../features/game_record/presentation/game_record_library_screen.dart';
import '../features/game_record/presentation/online_record_subscription_dialog.dart';
import '../features/opening_book/data/cloud_opening_book_repository.dart';
import '../features/opening_book/presentation/opening_book_settings_screen.dart';
import '../features/photo_recognition/data/tflite_piece_model_runner.dart';
import '../features/photo_recognition/domain/electronic_board_recognizer.dart';
import '../features/photo_recognition/domain/photo_recognition_classifier_factory.dart';
import '../features/settings/application/settings_controller.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/presentation/analysis_settings_screen.dart';
import '../features/settings/presentation/other_settings_screen.dart';
import '../features/sound/domain/sound_effect_player.dart';
import '../features/splash/presentation/splash_screen.dart';

enum _PhotoRecognitionSource { camera, gallery }

typedef LocalAnalysisClientFactory =
    AnalysisClient Function(AppSettings settings);
typedef AppUpdateControllerFactory =
    AppUpdateController Function(AppSettings settings);
typedef AppUpdateLauncher = Future<bool> Function(Uri uri);

const pikafishStartingFen =
    'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

class _TerminalAnalysisResult {
  const _TerminalAnalysisResult({required this.message, required this.scoreCp});

  final String message;
  final int scoreCp;
}

class PikafishApp extends StatelessWidget {
  const PikafishApp({
    super.key,
    this.analysisClient,
    this.localAnalysisClientFactory,
    this.settingsController,
    this.gameRecordController,
    this.onlineRecordRepository,
    this.openingBookRepository,
    this.gameAnimationExporter,
    this.appUpdateControllerFactory,
    this.appUpdateLauncher,
    this.soundEffectPlayer,
    this.enableStartupUpdateCheck = false,
    this.serverUrl = const String.fromEnvironment(
      'PIKAFISH_SERVER_URL',
      defaultValue: defaultServerUrl,
    ),
    this.accessKey = const String.fromEnvironment(
      'PIKAFISH_ACCESS_KEY',
      defaultValue: 'local-test-key',
    ),
    this.startupSplashDuration = Duration.zero,
  });

  final AnalysisClient? analysisClient;
  final LocalAnalysisClientFactory? localAnalysisClientFactory;
  final SettingsController? settingsController;
  final GameRecordController? gameRecordController;
  final OnlineRecordRepository? onlineRecordRepository;
  final CloudOpeningBookRepository? openingBookRepository;
  final GameAnimationExporter? gameAnimationExporter;
  final AppUpdateControllerFactory? appUpdateControllerFactory;
  final AppUpdateLauncher? appUpdateLauncher;
  final SoundEffectPlayer? soundEffectPlayer;
  final bool enableStartupUpdateCheck;
  final String serverUrl;
  final String accessKey;
  final Duration startupSplashDuration;

  @override
  Widget build(BuildContext context) {
    final home = _AnalysisHome(
      analysisClient: analysisClient,
      localAnalysisClientFactory: localAnalysisClientFactory,
      settingsController: settingsController,
      gameRecordController: gameRecordController,
      onlineRecordRepository: onlineRecordRepository,
      openingBookRepository: openingBookRepository,
      gameAnimationExporter: gameAnimationExporter,
      appUpdateControllerFactory: appUpdateControllerFactory,
      appUpdateLauncher: appUpdateLauncher,
      soundEffectPlayer: soundEffectPlayer,
      enableStartupUpdateCheck: enableStartupUpdateCheck,
      serverUrl: serverUrl,
      accessKey: accessKey,
    );

    return MaterialApp(
      title: '\u5f08\u8c61',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5A4)),
        useMaterial3: true,
      ),
      home: startupSplashDuration > Duration.zero
          ? SplashScreen(duration: startupSplashDuration, child: home)
          : home,
    );
  }
}

class _AnalysisHome extends StatefulWidget {
  const _AnalysisHome({
    required this.analysisClient,
    required this.localAnalysisClientFactory,
    required this.settingsController,
    required this.gameRecordController,
    required this.onlineRecordRepository,
    required this.openingBookRepository,
    required this.gameAnimationExporter,
    required this.appUpdateControllerFactory,
    required this.appUpdateLauncher,
    required this.soundEffectPlayer,
    required this.enableStartupUpdateCheck,
    required this.serverUrl,
    required this.accessKey,
  });

  final AnalysisClient? analysisClient;
  final LocalAnalysisClientFactory? localAnalysisClientFactory;
  final SettingsController? settingsController;
  final GameRecordController? gameRecordController;
  final OnlineRecordRepository? onlineRecordRepository;
  final CloudOpeningBookRepository? openingBookRepository;
  final GameAnimationExporter? gameAnimationExporter;
  final AppUpdateControllerFactory? appUpdateControllerFactory;
  final AppUpdateLauncher? appUpdateLauncher;
  final SoundEffectPlayer? soundEffectPlayer;
  final bool enableStartupUpdateCheck;
  final String serverUrl;
  final String accessKey;

  @override
  State<_AnalysisHome> createState() => _AnalysisHomeState();
}

class _AnalysisHomeState extends State<_AnalysisHome> {
  late PositionState _position;
  late final AnalysisController _analysisController;
  late final GameRecordController _gameRecordController;
  late final SoundEffectPlayer _soundEffectPlayer;
  late OnlineRecordRepository _onlineRecordRepository;
  late AppSettings _settings;
  BoardSquare? _selectedSquare;
  BoardSquare? _lastMoveFromSquare;
  BoardSquare? _lastMoveSquare;
  String? _openingBookPreviewMove;
  String? _openingBookPreviewFen;
  var _boardFlipped = false;
  var _variationCursor = 1;
  EnginePlaySide? _enginePlaySide;
  late EnginePlaySettings _enginePlaySettings;
  late AnalysisSource _activeAnalysisSource;
  Directory? _ownedRecordRoot;
  Timer? _recordPlaybackTimer;
  Timer? _inAppTipTimer;
  String? _lastEngineMoveFen;
  String? _pendingPonderMoveUci;
  String? _inAppTipMessage;
  var _showLocalFallbackAction = false;
  var _recordPlaybackActive = false;

  @override
  void initState() {
    super.initState();
    _gameRecordController =
        widget.gameRecordController ?? _createTemporaryGameRecordController();
    _settings = _effectiveSettings(widget.settingsController?.settings);
    _soundEffectPlayer = widget.soundEffectPlayer ?? AssetSoundEffectPlayer();
    if (widget.gameRecordController == null) {
      _restoreLastStartupPositionIfNeeded();
    }
    _onlineRecordRepository =
        widget.onlineRecordRepository ??
        _createOnlineRecordRepository(_settings);
    _gameRecordController.addListener(_handleGameRecordChanged);
    if (widget.gameRecordController == null) {
      unawaited(_gameRecordController.load());
    }
    _position = _gameRecordController.state.currentPosition;
    _enginePlaySettings = _settings.enginePlaySettings;
    _activeAnalysisSource = AnalysisSource.online;
    _analysisController = AnalysisController(client: widget.analysisClient);
    _analysisController.setMultipv(_settings.multipv);
    _analysisController.addListener(_handleAnalysisChanged);
    widget.settingsController?.addListener(_handleSettingsChanged);
    if (widget.enableStartupUpdateCheck) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_checkForAppUpdate(silent: true));
        }
      });
    }
  }

  @override
  void dispose() {
    _recordPlaybackTimer?.cancel();
    _inAppTipTimer?.cancel();
    widget.settingsController?.removeListener(_handleSettingsChanged);
    _gameRecordController.removeListener(_handleGameRecordChanged);
    if (widget.gameRecordController == null) {
      _gameRecordController.dispose();
      final root = _ownedRecordRoot;
      if (root != null) {
        unawaited(root.delete(recursive: true).catchError((_) => root));
      }
    }
    _analysisController.removeListener(_handleAnalysisChanged);
    _analysisController.dispose();
    _soundEffectPlayer.dispose();
    super.dispose();
  }

  GameRecordController _createTemporaryGameRecordController() {
    final root = Directory.systemTemp.createTempSync('pikafish_records_');
    _ownedRecordRoot = root;
    return GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse(pikafishStartingFen),
    );
  }

  void _restoreLastStartupPositionIfNeeded() {
    if (!_settings.restoreLastPositionOnStartup) {
      return;
    }
    final lastFen = widget.settingsController?.loadLastPositionFen();
    if (lastFen == null || lastFen.trim().isEmpty) {
      return;
    }
    try {
      final position = FenCodec.parse(lastFen);
      _gameRecordController.replaceCurrent(
        GameRecordTree.initial(position).record,
      );
    } on FormatException {
      // Ignore stale or malformed local cache.
    }
  }

  OnlineRecordRepository _createOnlineRecordRepository(AppSettings settings) {
    return HttpOnlineRecordRepository(
      baseUri: onlineRecordBaseUriFromServerUrl(settings.serverUrl),
      accessKey: settings.accessKey,
    );
  }

  AppUpdateController _createAppUpdateController(AppSettings settings) {
    final factory = widget.appUpdateControllerFactory;
    if (factory != null) {
      return factory(settings);
    }
    return AppUpdateController(
      repository: HttpAppUpdateRepository(
        baseUri: appReleaseBaseUriFromServerUrl(settings.serverUrl),
      ),
    );
  }

  void _handleGameRecordChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      _position = _gameRecordController.state.currentPosition;
    });
  }

  @override
  Widget build(BuildContext context) {
    final analysisState = _analysisController.state;
    final isConnecting =
        analysisState.connection == AnalysisConnectionState.connecting;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 42,
        titleSpacing: 2,
        title: AnalysisToolbar(
          analysisEnabled: analysisState.enabled,
          isConnecting: isConnecting,
          canGoBack: _gameRecordController.state.canGoPrevious,
          canGoForward: _gameRecordController.state.canGoNext,
          boardFlipped: _boardFlipped,
          boardThemeId: _settings.boardThemeId,
          enginePlaySide: _enginePlaySide,
          backgroundThinkingActive: _currentBackgroundThinkingActive,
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final useSideBySide =
                    constraints.maxWidth >= 700 &&
                    constraints.maxWidth > constraints.maxHeight;
                final compactPanel =
                    useSideBySide || constraints.maxWidth <= 520;
                final board = _BoardVisualViewport(
                  boardThemeId: _settings.boardThemeId,
                  child: BoardView(
                    position: _position,
                    boardThemeId: _settings.boardThemeId,
                    flipped: _boardFlipped,
                    selectedSquare: _selectedSquare,
                    lastMoveFromSquare: _lastMoveFromSquare,
                    lastMoveSquare: _lastMoveSquare,
                    onSquareTap: _handleSquareTap,
                    onMoveRequested: _tryMove,
                    arrows: _boardArrows(analysisState),
                  ),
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
            if (_inAppTipMessage case final tipMessage?)
              _InAppTip(message: tipMessage),
          ],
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
        AnalysisPanel(
          state: analysisState,
          compact: compactPanel,
          hideScore: _settings.hideScore,
          hideThinkingDetails: _settings.hideThinkingDetails,
          maxThinkingMoveCount: _settings.maxThinkingMoveCount,
          scorePerspective: scorePerspectiveForBoardFlipped(_boardFlipped),
          openingBookSettings: _settings.openingBookSettings,
          openingBookRepository: widget.openingBookRepository,
          onOpeningBookPreviewMoveChanged: _setOpeningBookPreviewMove,
          recordState: _gameRecordController.state,
          onRecordNodeSelected: _goToRecordNode,
          onRecordBranchSelected: _goToRecordBranch,
          onRecordCommentChanged: _updateRecordComment,
          recordPlaybackActive: _recordPlaybackActive,
          onRecordPlaybackToggled: _toggleRecordPlayback,
          onRecordGoFirst: _goToFirstRecordPosition,
          onRecordGoPrevious: _goToPreviousPosition,
          onRecordGoNext: _goToNextPosition,
          onRecordGoLast: _goToLastRecordPosition,
          onErrorDismissed: _analysisController.dismissError,
        ),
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
      soundEffectsEnabled:
          settings?.soundEffectsEnabled ??
          const AppSettings.defaults().soundEffectsEnabled,
      restoreLastPositionOnStartup:
          settings?.restoreLastPositionOnStartup ??
          const AppSettings.defaults().restoreLastPositionOnStartup,
      moveHintDisplayMode:
          settings?.moveHintDisplayMode ??
          const AppSettings.defaults().moveHintDisplayMode,
      openingBookSettings:
          settings?.openingBookSettings ??
          const AppSettings.defaults().openingBookSettings,
      hideScore: settings?.hideScore ?? const AppSettings.defaults().hideScore,
      hideThinkingDetails:
          settings?.hideThinkingDetails ??
          const AppSettings.defaults().hideThinkingDetails,
      maxThinkingMoveCount:
          settings?.maxThinkingMoveCount ??
          const AppSettings.defaults().maxThinkingMoveCount,
      enginePlaySettings:
          settings?.enginePlaySettings ??
          const AppSettings.defaults().enginePlaySettings,
    );
  }

  void _applySettings(AppSettings settings) {
    final nextSettings = _effectiveSettings(settings);
    final nextMultipv = nextSettings.multipv;
    if (widget.onlineRecordRepository == null &&
        (nextSettings.serverUrl != _settings.serverUrl ||
            nextSettings.accessKey != _settings.accessKey)) {
      _onlineRecordRepository = _createOnlineRecordRepository(nextSettings);
    }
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
      case AnalysisToolbarMenuAction.onlineRegistration:
        _openSettings();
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
      case AnalysisToolbarMenuAction.openingBookSettings:
        _openOpeningBookSettings();
        break;
      case AnalysisToolbarMenuAction.otherSettings:
        _openOtherSettings();
        break;
      case AnalysisToolbarMenuAction.editPosition:
        _openPositionEditor();
        break;
      case AnalysisToolbarMenuAction.gameRecordMenu:
        break;
      case AnalysisToolbarMenuAction.copyPosition:
        unawaited(_copyPosition());
        break;
      case AnalysisToolbarMenuAction.copyGame:
        unawaited(_copyGame());
        break;
      case AnalysisToolbarMenuAction.pastePositionOrGame:
        unawaited(_pastePositionOrGame());
        break;
      case AnalysisToolbarMenuAction.exportAnimatedGif:
        unawaited(_exportCurrentGameAnimation());
        break;
      case AnalysisToolbarMenuAction.gameRecords:
      case AnalysisToolbarMenuAction.openGame:
        unawaited(_openGameRecordLibrary());
        break;
      case AnalysisToolbarMenuAction.saveGame:
        unawaited(_saveCurrentGame());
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
      case AnalysisToolbarMenuAction.onlineSubscriptions:
        unawaited(_openOnlineSubscriptions());
        break;
      case AnalysisToolbarMenuAction.checkUpdates:
        unawaited(_checkForAppUpdate(silent: false));
        break;
      case AnalysisToolbarMenuAction.toggleBackgroundThinking:
        unawaited(_toggleCurrentBackgroundThinking());
        break;
    }
  }

  Future<void> _openSettingsSubmenu() async {
    final action = await showModalBottomSheet<AnalysisToolbarMenuAction>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: ListView(
              shrinkWrap: true,
              children: const [
                _SettingsSubmenuRow(
                  iconName: 'cpu',
                  label: '\u5f15\u64ce\u5207\u6362',
                  action: AnalysisToolbarMenuAction.engineSettings,
                ),
                _SettingsSubmenuRow(
                  iconName: 'tech',
                  label: '\u672c\u5730\u5f15\u64ce\u8bca\u65ad',
                  action: AnalysisToolbarMenuAction.localEngineDiagnostics,
                ),
                _SettingsSubmenuRow(
                  iconName: 'book',
                  label: '\u5f00\u5c40\u5e93\u8bbe\u7f6e',
                  action: AnalysisToolbarMenuAction.openingBookSettings,
                ),
                _SettingsSubmenuRow(
                  iconName: 'other',
                  label: '\u5176\u4ed6\u8bbe\u7f6e',
                  action: AnalysisToolbarMenuAction.otherSettings,
                ),
                _SettingsSubmenuRow(
                  iconName: 'phone',
                  label: '\u624b\u673a\u6743\u9650\u8bbe\u7f6e',
                  enabled: false,
                ),
              ],
            ),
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
    _cancelPendingPonder();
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
    if (_analysisController.state.enabled) {
      _analysisController.updatePosition(FenCodec.write(_position));
    }
  }

  void _toggleRecordPlayback() {
    if (_recordPlaybackActive) {
      _stopRecordPlayback();
      return;
    }
    _startRecordPlayback();
  }

  void _startRecordPlayback() {
    if (!_gameRecordController.state.canGoNext) {
      return;
    }

    _recordPlaybackTimer?.cancel();
    setState(() => _recordPlaybackActive = true);
    _recordPlaybackTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _advanceRecordPlayback(),
    );
  }

  void _stopRecordPlayback({bool notify = true}) {
    _recordPlaybackTimer?.cancel();
    _recordPlaybackTimer = null;
    if (!_recordPlaybackActive) {
      return;
    }
    _recordPlaybackActive = false;
    if (notify && mounted) {
      setState(() {});
    }
  }

  void _advanceRecordPlayback() {
    if (!_gameRecordController.state.canGoNext) {
      _stopRecordPlayback();
      return;
    }

    _goToNextPosition(stopPlayback: false);
    if (!_gameRecordController.state.canGoNext) {
      _stopRecordPlayback();
    }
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
    unawaited(_resetPositionAsync());
  }

  Future<void> _resetPositionAsync() async {
    _stopRecordPlayback();
    _cancelPendingPonder();
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
    }
    _analysisController.disable();
    _analysisController.dismissError();

    final startingPosition = FenCodec.parse(pikafishStartingFen);
    await _gameRecordController.resetTo(startingPosition);
    if (!mounted) {
      return;
    }
    setState(() {
      _position = startingPosition;
      _selectedSquare = null;
      _lastMoveFromSquare = null;
      _lastMoveSquare = null;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
    });
    _persistLastPosition(FenCodec.write(startingPosition));
    unawaited(_ensureEngineAnalysis());
  }

  Future<void> _toggleAnalysis() async {
    if (_analysisController.state.enabled) {
      _cancelPendingPonder();
      _analysisController.stopAnalysis();
      return;
    }

    await _startAnalysis();
  }

  bool get _currentBackgroundThinkingActive {
    if (_settings.analysisSource == AnalysisSource.local) {
      return _settings.localPonder;
    }
    return _enginePlaySettings.backgroundThinking;
  }

  Future<void> _toggleCurrentBackgroundThinking() async {
    final currentlyActive = _currentBackgroundThinkingActive;
    if (currentlyActive) {
      _cancelPendingPonder();
    }

    final nextSettings = _settings.analysisSource == AnalysisSource.local
        ? _settings.copyWith(localPonder: !currentlyActive)
        : _settings.copyWith(
            enginePlaySettings: _enginePlaySettings.copyWith(
              backgroundThinking: !currentlyActive,
            ),
          );

    final controller = widget.settingsController;
    if (controller == null) {
      _applySettings(nextSettings);
      return;
    }
    await controller.save(nextSettings);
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

    if (source == _PhotoRecognitionSource.camera) {
      _showSnackBar('拍照识别会在下一阶段接入，请先从图库选择截图');
      return;
    }

    late final Uint8List? bytes;
    try {
      bytes = await _pickGalleryImageBytes();
    } on Object {
      if (mounted) {
        _showSnackBar('无法读取图片');
      }
      return;
    }
    if (!mounted || bytes == null) {
      return;
    }

    try {
      final result = await _recognizeImageWithProgress(bytes);
      if (!mounted) {
        return;
      }
      final message = result.unresolvedPieceCount > 0
          ? '识别完成，${result.unresolvedPieceCount} 个棋子需要手动复核'
          : '识别完成，请复核后保存';
      _showSnackBar(message);
      await _openPositionEditor(initialPosition: result.position);
    } on PhotoRecognitionException catch (error) {
      if (mounted) {
        _showSnackBar(error.message);
      }
    } on Object {
      if (mounted) {
        _showSnackBar('识别失败，请换一张清晰截图');
      }
    }
  }

  Future<Uint8List?> _pickGalleryImageBytes() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (file == null) {
      return null;
    }
    return file.readAsBytes();
  }

  Future<PhotoRecognitionResult> _recognizeImageWithProgress(
    Uint8List bytes,
  ) async {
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

    try {
      await Future<void>.delayed(Duration.zero);
      TflitePieceModelRunner? modelRunner;
      try {
        modelRunner = await TflitePieceModelRunner.load();
      } on Object {
        modelRunner = null;
      }
      try {
        final classifier = PhotoRecognitionClassifierFactory.build(
          modelRunner: modelRunner,
        );
        return await ElectronicBoardRecognizer(
          classifier: classifier,
        ).recognize(bytes);
      } finally {
        modelRunner?.close();
      }
    } finally {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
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

  Future<void> _openOpeningBookSettings() async {
    final edited = await Navigator.of(context).push<AppSettings>(
      MaterialPageRoute(
        builder: (context) =>
            OpeningBookSettingsScreen(initialSettings: _settings),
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

  Future<void> _openPositionEditor({PositionState? initialPosition}) async {
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
    }

    final edited = await Navigator.of(context).push<PositionState>(
      MaterialPageRoute(
        builder: (context) => PositionEditorScreen(
          initialPosition: initialPosition ?? _position,
          boardThemeId: _settings.boardThemeId,
        ),
      ),
    );

    if (!mounted || edited == null) {
      return;
    }

    _replaceCurrentPosition(edited, updateAnalysis: false);
  }

  Future<void> _copyPosition() async {
    await Clipboard.setData(
      ClipboardData(
        text: ClipboardRecordCodec.copyPositionText(
          _gameRecordController.state.currentPosition,
        ),
      ),
    );
    _showSnackBar('\u5c40\u9762\u5df2\u590d\u5236');
  }

  Future<void> _copyGame() async {
    await Clipboard.setData(
      ClipboardData(
        text: ClipboardRecordCodec.copyGameText(
          _gameRecordController.state.tree.record,
        ),
      ),
    );
    _showSnackBar('\u68cb\u8c31\u5df2\u590d\u5236');
  }

  Future<void> _pastePositionOrGame() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) {
      return;
    }

    final text = data?.text;
    if (text == null || text.trim().isEmpty) {
      _showSnackBar('\u526a\u8d34\u677f\u4e3a\u7a7a');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          content: const Text(
            '\u7c98\u8d34\u5c40\u9762\u4ee3\u7801\u5c06\u4e22\u5931\u5f53\u524d\u5c40\u9762\uff0c'
            '\u786e\u5b9e\u8981\u7c98\u8d34\u5c40\u9762\u4ee3\u7801\u5230\u5f53\u524d\u68cb\u76d8\u5417',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('\u53d6\u6d88'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('\u786e\u5b9a'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) {
      return;
    }

    try {
      final result = ClipboardRecordCodec.parsePasteText(text);
      if (_analysisController.state.enabled) {
        _analysisController.stopAnalysis();
      }
      _stopRecordPlayback();
      _gameRecordController.replaceCurrent(result.record);
      _afterRecordPositionChanged(updateAnalysis: false);
      _showSnackBar('\u5c40\u9762\u5df2\u7c98\u8d34');
    } on FormatException catch (error) {
      _showSnackBar(
        '\u65e0\u6cd5\u89e3\u6790\u526a\u8d34\u677f\uff1a${error.message}',
      );
    }
  }

  Future<void> _saveCurrentGame() async {
    await _gameRecordController.saveCurrent();
    _showSnackBar('\u68cb\u8c31\u5df2\u4fdd\u5b58');
  }

  Future<void> _exportCurrentGameAnimation() async {
    _showSnackBar('\u6b63\u5728\u5bfc\u51fa\u52a8\u56fe...');
    final exporter =
        widget.gameAnimationExporter ?? const GifGameAnimationExporter();
    final tree = _gameRecordController.state.tree;
    try {
      final result = await exporter.export(
        record: tree.record,
        currentNodeId: tree.currentNode.id,
        boardThemeId: _settings.boardThemeId,
        flipped: _boardFlipped,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _showSnackBar(
        result.frameCount > 1
            ? '\u52a8\u56fe\u5df2\u4fdd\u5b58\u5230\u76f8\u518c'
            : '\u5f53\u524d\u5c40\u9762\u5df2\u4fdd\u5b58\u5230\u76f8\u518c',
      );
    } on GameAnimationExportException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      _showSnackBar(error.message);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      _showSnackBar('\u5bfc\u51fa\u52a8\u56fe\u5931\u8d25');
    }
  }

  Future<void> _openGameRecordLibrary() async {
    await _gameRecordController.load();
    if (!mounted) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeContext) {
          return GameRecordLibraryScreen(
            savedRecords: _gameRecordController.state.savedRecords,
            historyRecords: _gameRecordController.state.historyRecords,
            onOpen: (collection, id) {
              unawaited(_loadRecordFromLibrary(routeContext, collection, id));
            },
            onRename: (collection, id, title) async {
              await _gameRecordController.renameRecord(
                collection: collection,
                id: id,
                title: title,
              );
            },
            onDelete: (collection, id) async {
              await _gameRecordController.deleteRecord(
                collection: collection,
                id: id,
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _loadRecordFromLibrary(
    BuildContext routeContext,
    RecordCollection collection,
    String id,
  ) async {
    await _gameRecordController.loadRecord(collection: collection, id: id);
    if (!mounted || !routeContext.mounted) {
      return;
    }
    _stopRecordPlayback();
    Navigator.of(routeContext).pop();
    _afterRecordPositionChanged(updateAnalysis: false);
    _showSnackBar('\u68cb\u8c31\u5df2\u7ecf\u6253\u5f00');
  }

  Future<void> _openOnlineSubscriptions() async {
    final request = await showOnlineRecordSubscriptionDialog(
      context: context,
      repository: _onlineRecordRepository,
      savedRecords: _gameRecordController.state.savedRecords,
    );
    if (!mounted || request == null) {
      return;
    }

    try {
      final record = await _onlineRecordRepository.downloadRecord(
        request.record.id,
      );
      await _gameRecordController.saveDownloadedSubscription(record);
      if (!mounted) {
        return;
      }
      _showSnackBar(request.isUpdate ? '棋谱已更新' : '棋谱已保存');
    } on OnlineRecordHttpException catch (error) {
      _showSnackBar(_onlineRecordErrorMessage(error.code));
    } on FormatException {
      _showSnackBar('棋谱格式错误');
    } on StateError {
      _showSnackBar('棋谱下载失败');
    } catch (_) {
      _showSnackBar('棋谱下载失败');
    }
  }

  String _onlineRecordErrorMessage(String code) {
    return switch (code) {
      'unauthorized' => '订阅接口未授权',
      'record_locked' => '棋谱无下载权限',
      'category_not_found' => '分类不存在',
      'record_not_found' => '棋谱不存在',
      _ => '棋谱下载失败',
    };
  }

  Future<void> _checkForAppUpdate({required bool silent}) async {
    final result = await _createAppUpdateController(_settings).checkForUpdate();
    if (!mounted) {
      return;
    }

    final release = result.release;
    if (result.updateAvailable && release != null) {
      await showAppUpdateDialog(
        context: context,
        currentVersion: result.currentVersion,
        release: release,
        onDownload: () {
          unawaited(_openAppReleaseDownload(release.apkUrl));
        },
      );
      return;
    }

    if (!silent && result.message != null) {
      _showSnackBar(result.message!);
    }
  }

  Future<void> _openAppReleaseDownload(Uri apkUrl) async {
    final launcher = widget.appUpdateLauncher;
    final opened = launcher == null
        ? await launchUrl(apkUrl, mode: LaunchMode.externalApplication)
        : await launcher(apkUrl);
    if (!opened) {
      _showSnackBar('无法打开下载地址，请稍后再试');
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showInAppTip(String message) {
    if (!mounted) {
      return;
    }
    _inAppTipTimer?.cancel();
    setState(() => _inAppTipMessage = message);
    _inAppTipTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) {
        return;
      }
      setState(() => _inAppTipMessage = null);
    });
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
        !MoveRules.isLegalShapeMove(_position, from, to)) {
      return;
    }

    if (MoveRules.leavesMovingSideInCheck(_position, from, to)) {
      setState(() => _selectedSquare = null);
      _showInAppTip('\u7981\u6b62\u9001\u5c06');
      return;
    }

    _recordMove(from, to);
  }

  void _goToFirstRecordPosition() {
    _stopRecordPlayback();
    if (_gameRecordController.state.currentNode.parentId == null) {
      return;
    }
    _gameRecordController.goFirst();
    _afterRecordPositionChanged();
  }

  void _goToPreviousPosition({bool stopPlayback = true}) {
    if (stopPlayback) {
      _stopRecordPlayback();
    }
    if (!_gameRecordController.state.canGoPrevious) {
      return;
    }
    _gameRecordController.goPrevious();
    _afterRecordPositionChanged();
  }

  void _goToNextPosition({bool stopPlayback = true}) {
    if (stopPlayback) {
      _stopRecordPlayback();
    }
    if (!_gameRecordController.state.canGoNext) {
      return;
    }
    _gameRecordController.goNext();
    _afterRecordPositionChanged();
  }

  void _goToLastRecordPosition() {
    _stopRecordPlayback();
    final currentNodeId = _gameRecordController.state.currentNode.id;
    _gameRecordController.goLast();
    if (_gameRecordController.state.currentNode.id == currentNodeId) {
      return;
    }
    _afterRecordPositionChanged();
  }

  void _recordMove(
    BoardSquare from,
    BoardSquare to, {
    bool updateAnalysis = true,
  }) {
    _stopRecordPlayback();
    final captured = _position.pieceAt(to.file, to.rank) != null;
    final uci = UciMove(from: from, to: to).toString();
    _gameRecordController.recordMove(uci);
    final nextPosition = _gameRecordController.state.currentPosition;
    final nextFen = FenCodec.write(nextPosition);
    setState(() {
      _position = nextPosition;
      _selectedSquare = null;
      _lastMoveFromSquare = from;
      _lastMoveSquare = to;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
    });
    _persistLastPosition(nextFen);
    _playMoveSound(captured: captured);

    if (updateAnalysis && _showTerminalResultIfAny(nextPosition)) {
      return;
    }
    if (updateAnalysis) {
      _clearTerminalResultIfNeeded();
    }
    if (updateAnalysis && _resolvePendingPonder(uci, nextFen)) {
      return;
    }
    if (updateAnalysis && _analysisController.state.enabled) {
      _analysisController.updatePosition(nextFen);
    }
    if (updateAnalysis) {
      unawaited(_ensureEngineAnalysis());
    }
  }

  void _afterRecordPositionChanged({bool updateAnalysis = true}) {
    _cancelPendingPonder();
    final nextPosition = _gameRecordController.state.currentPosition;
    final currentMove = _gameRecordController.state.currentNode.parsedMove;
    final nextFen = FenCodec.write(nextPosition);
    setState(() {
      _position = nextPosition;
      _selectedSquare = null;
      _lastMoveFromSquare = currentMove?.from;
      _lastMoveSquare = currentMove?.to;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
    });
    _persistLastPosition(nextFen);

    if (updateAnalysis && _showTerminalResultIfAny(nextPosition)) {
      return;
    }
    if (updateAnalysis) {
      _clearTerminalResultIfNeeded();
    }
    if (updateAnalysis && _analysisController.state.enabled) {
      _analysisController.updatePosition(nextFen);
    }
    if (updateAnalysis) {
      unawaited(_ensureEngineAnalysis());
    }
  }

  void _replaceCurrentPosition(
    PositionState position, {
    bool updateAnalysis = true,
  }) {
    _stopRecordPlayback();
    _cancelPendingPonder();
    _gameRecordController.replaceCurrent(
      GameRecordTree.initial(position).record,
    );
    setState(() {
      _position = position;
      _selectedSquare = null;
      _lastMoveFromSquare = null;
      _lastMoveSquare = null;
      _variationCursor = 1;
      _lastEngineMoveFen = null;
    });

    final nextFen = FenCodec.write(position);
    _persistLastPosition(nextFen);
    if (updateAnalysis && _showTerminalResultIfAny(position)) {
      return;
    }
    if (updateAnalysis) {
      _clearTerminalResultIfNeeded();
    }
    if (updateAnalysis && _analysisController.state.enabled) {
      _analysisController.updatePosition(nextFen);
    }
    if (updateAnalysis) {
      unawaited(_ensureEngineAnalysis());
    }
  }

  void _goToRecordNode(String nodeId) {
    _stopRecordPlayback();
    _gameRecordController.goToNode(nodeId);
    _afterRecordPositionChanged();
  }

  void _goToRecordBranch(String nodeId) {
    _stopRecordPlayback();
    _gameRecordController.goToNode(nodeId);
    _afterRecordPositionChanged();
  }

  void _updateRecordComment(String comment) {
    _gameRecordController.updateComment(comment);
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
      _recordMove(move.from, move.to);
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

    final shouldStartPonder = _shouldStartPonder(bestLine);
    final applied = _applyCandidateUciMove(
      bestLine.pv.first,
      allowEngineSide: true,
      updateAnalysis: !shouldStartPonder,
    );
    if (applied) {
      _lastEngineMoveFen = currentFen;
      if (shouldStartPonder && !_startPonderAfterEngineMove(bestLine)) {
        _analysisController.updatePosition(FenCodec.write(_position));
      }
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

  bool _applyCandidateUciMove(
    String uci, {
    required bool allowEngineSide,
    bool updateAnalysis = true,
  }) {
    try {
      final move = UciMove.parse(uci);
      final piece = _position.pieceAt(move.from.file, move.from.rank);
      if (!_canSelect(piece, allowEngineSide: allowEngineSide) ||
          !MoveRules.isLegalMove(_position, move.from, move.to)) {
        return false;
      }
      _recordMove(move.from, move.to, updateAnalysis: updateAnalysis);
      return true;
    } on FormatException {
      return false;
    }
  }

  bool _shouldStartPonder(MoveLine bestLine) {
    return _currentBackgroundThinkingActive &&
        _analysisController.canPonder &&
        _enginePlaySide != null &&
        bestLine.pv.length > 1;
  }

  bool _startPonderAfterEngineMove(MoveLine bestLine) {
    if (!_shouldStartPonder(bestLine)) {
      return false;
    }

    try {
      final predictedUci = bestLine.pv[1];
      final predictedMove = UciMove.parse(predictedUci);
      final piece = _position.pieceAt(
        predictedMove.from.file,
        predictedMove.from.rank,
      );
      if (!_canSelect(piece, allowEngineSide: false) ||
          !MoveRules.isLegalMove(
            _position,
            predictedMove.from,
            predictedMove.to,
          )) {
        return false;
      }

      final predictedPosition = _position.movePiece(
        predictedMove.from,
        predictedMove.to,
      );
      _pendingPonderMoveUci = predictedUci;
      _analysisController.startPonder(FenCodec.write(predictedPosition));
      return true;
    } on Object {
      return false;
    }
  }

  bool _resolvePendingPonder(String actualMoveUci, String actualFen) {
    final pendingMoveUci = _pendingPonderMoveUci;
    if (pendingMoveUci == null) {
      return false;
    }

    _pendingPonderMoveUci = null;
    if (actualMoveUci == pendingMoveUci &&
        _currentBackgroundThinkingActive &&
        _analysisController.canPonder &&
        _isEngineTurn) {
      _analysisController.ponderHit(actualFen);
      return true;
    }

    _analysisController.stopPonder();
    return false;
  }

  void _cancelPendingPonder() {
    if (_pendingPonderMoveUci == null) {
      return;
    }
    _pendingPonderMoveUci = null;
    _analysisController.stopPonder();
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
    if (_showTerminalResultIfAny(_position)) {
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

        await _useAnalysisSource(AnalysisSource.online, force: true);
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
      }
    }
  }

  bool _showTerminalResultIfAny(PositionState position) {
    final result = _terminalResult(position);
    if (result == null) {
      return false;
    }

    _cancelPendingPonder();
    if (_analysisController.state.enabled) {
      _analysisController.stopAnalysis();
    }
    _analysisController.showTerminalResult(
      fen: FenCodec.write(position),
      message: result.message,
      scoreCp: result.scoreCp,
    );
    return true;
  }

  void _clearTerminalResultIfNeeded() {
    if (_analysisController.state.terminalMessage == null) {
      return;
    }
    _analysisController.disable();
  }

  _TerminalAnalysisResult? _terminalResult(PositionState position) {
    final losingColor = _pieceColorForSide(position.sideToMove);
    if (!MoveRules.isCheckmate(position, losingColor)) {
      return null;
    }

    final redWon = losingColor == PieceColor.black;
    return _TerminalAnalysisResult(
      message: redWon
          ? '\u606d\u559c\u4f60\uff0c\u4f60\u8d62\u4e86\uff01'
          : '\u4f60\u8f93\u4e86\uff0c\u8bf7\u518d\u63a5\u518d\u5389\u3002',
      scoreCp: redWon ? analysisMateWinScoreCp : -analysisMateWinScoreCp,
    );
  }

  PieceColor _pieceColorForSide(SideToMove side) {
    return switch (side) {
      SideToMove.red => PieceColor.red,
      SideToMove.black => PieceColor.black,
    };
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

    await _analysisController.useClient(
      _createAnalysisClient(source),
      force: force,
    );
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

  List<BoardArrow> _boardArrows(AnalysisState state) {
    final openingBookPreview = _openingBookPreviewArrow();
    if (openingBookPreview != null) {
      return [openingBookPreview];
    }
    final showAnalysisArrows = switch (_settings.moveHintDisplayMode) {
      MoveHintDisplayMode.always => state.enabled,
      MoveHintDisplayMode.analysisOnly => state.enabled,
      MoveHintDisplayMode.never => false,
    };
    return [
      if (showAnalysisArrows) ..._analysisArrows(state),
      if (_recordBranchPreviewArrow() case final arrow?) arrow,
    ];
  }

  void _setOpeningBookPreviewMove(String? move) {
    final currentFen = FenCodec.write(_position);
    if (_openingBookPreviewMove == move &&
        (move == null || _openingBookPreviewFen == currentFen)) {
      return;
    }
    setState(() {
      _openingBookPreviewMove = move;
      _openingBookPreviewFen = move == null ? null : currentFen;
    });
  }

  BoardArrow? _openingBookPreviewArrow() {
    final moveText = _openingBookPreviewMove;
    if (moveText == null ||
        _openingBookPreviewFen != FenCodec.write(_position)) {
      return null;
    }
    try {
      final move = UciMove.parse(moveText);
      return BoardArrow(
        from: move.from,
        to: move.to,
        rank: 1,
        color: Color(_settings.ownArrowColorValue),
      );
    } on FormatException {
      return null;
    }
  }

  List<BoardArrow> _analysisArrows(AnalysisState state) {
    final boardArrows = <BoardArrow>[];
    if (state.currentFen != FenCodec.write(_position)) {
      return boardArrows;
    }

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

  BoardArrow? _recordBranchPreviewArrow() {
    final tree = _gameRecordController.state.tree;
    final branchParent = tree.branchParentForCurrent();
    if (branchParent.children.length < 2) {
      return null;
    }

    final move = tree.selectedBranchForCurrent()?.parsedMove;
    if (move == null) {
      return null;
    }

    return BoardArrow(
      from: move.from,
      to: move.to,
      color: Color(_settings.ownArrowColorValue),
    );
  }

  int _arrowColorValueForPly(int plyIndex) {
    return plyIndex.isEven
        ? _settings.ownArrowColorValue
        : _settings.opponentArrowColorValue;
  }

  void _playMoveSound({required bool captured}) {
    if (!_settings.soundEffectsEnabled) {
      return;
    }
    final sound = captured
        ? _soundEffectPlayer.playCapture()
        : _soundEffectPlayer.playMove();
    unawaited(sound.catchError((_) {}));
  }

  void _persistLastPosition(String fen) {
    final controller = widget.settingsController;
    if (controller == null) {
      return;
    }
    unawaited(controller.saveLastPositionFen(fen));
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

class _SettingsSubmenuRow extends StatelessWidget {
  const _SettingsSubmenuRow({
    required this.iconName,
    required this.label,
    this.action,
    this.enabled = true,
  });

  final String iconName;
  final String label;
  final AnalysisToolbarMenuAction? action;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: enabled
          ? colorScheme.onSurface
          : colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
      fontWeight: FontWeight.w600,
    );

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: enabled && action != null
          ? () => Navigator.of(context).pop(action)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            AppMenuSvgIcon(iconName, enabled: enabled, size: 24),
            const SizedBox(width: 18),
            Expanded(child: Text(label, style: textStyle)),
          ],
        ),
      ),
    );
  }
}

class _InAppTip extends StatelessWidget {
  const _InAppTip({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, 0.42),
        child: Material(
          key: const ValueKey('in_app_tip'),
          color: Colors.transparent,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border.all(color: const Color(0xFFE4D6E8)),
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: Text(
                message,
                key: const ValueKey('in_app_tip_message'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: const Color(0xFFC13B8A),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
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
        children: [board, panel],
      ),
    );
  }
}

class _BoardVisualViewport extends StatelessWidget {
  const _BoardVisualViewport({required this.boardThemeId, required this.child});

  static const _wood2VisualScale = 1.075;

  final String boardThemeId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (boardThemeId != 'wood2') {
      return child;
    }

    return ClipRect(
      key: const ValueKey('wood2_board_visual_zoom'),
      child: Transform.scale(
        scale: _wood2VisualScale,
        alignment: Alignment.center,
        child: child,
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
