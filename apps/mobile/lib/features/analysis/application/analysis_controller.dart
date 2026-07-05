import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_score.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';

class AnalysisController extends ChangeNotifier {
  AnalysisController({AnalysisClient? client})
    : _client = client ?? AnalysisWsClient();

  static const _maxScoreHistoryPoints = 60;

  AnalysisClient _client;
  StreamSubscription<ServerMessage>? _clientSubscription;
  var _connected = false;
  String? _requestedFen;
  AnalysisState _state = AnalysisState.initial();

  AnalysisState get state => _state;

  Future<void> useClient(AnalysisClient client, {bool force = false}) async {
    if (identical(_client, client) && !force) {
      return;
    }

    final previousClient = _client;
    final previousSubscription = _clientSubscription;
    _clientSubscription = null;
    _connected = false;
    final cancelPreviousSubscription = previousSubscription?.cancel();
    if (cancelPreviousSubscription != null) {
      unawaited(cancelPreviousSubscription.catchError((Object _) {}));
    }
    if (!identical(previousClient, client)) {
      unawaited(previousClient.close().catchError((Object _) {}));
    }
    _client = client;
    _setState(
      _state.copyWith(
        connection: _state.enabled
            ? AnalysisConnectionState.ready
            : AnalysisConnectionState.disconnected,
        errorText: null,
      ),
    );
  }

  void setMultipv(int multipv) {
    RangeError.checkValueInInterval(multipv, 1, 6, 'multipv');
    _setState(_state.copyWith(multipv: multipv));
  }

  void enable(String fen) {
    _setState(
      _state
          .copyWith(
            enabled: true,
            connection: AnalysisConnectionState.analyzing,
            currentFen: fen,
            scoreHistory: const [],
          )
          .clearErrorText(),
    );
  }

  void disable({bool keepAnalysisData = false}) {
    _requestedFen = null;
    if (keepAnalysisData) {
      _setState(
        _state.copyWith(
          enabled: false,
          connection: AnalysisConnectionState.ready,
          queuePosition: null,
          queueMax: null,
          errorText: null,
        ),
      );
      return;
    }

    _setState(
      _state.clearAnalysisData(
        enabled: false,
        connection: AnalysisConnectionState.ready,
      ),
    );
  }

  Future<void> connect(Uri uri, {required String accessKey}) async {
    if (_connected) {
      return;
    }

    _setState(
      _state.copyWith(
        connection: AnalysisConnectionState.connecting,
        errorText: null,
      ),
    );

    _clientSubscription ??= _client.messages.listen(
      handleServerMessage,
      onError: _handleClientError,
    );

    try {
      await _client.connect(uri, accessKey: accessKey);
      _connected = true;
      _setState(
        _state.copyWith(
          connection: _state.enabled
              ? AnalysisConnectionState.analyzing
              : AnalysisConnectionState.ready,
          errorText: null,
        ),
      );
    } on Object catch (error) {
      _handleClientError(error);
      rethrow;
    }
  }

  void startAnalysis(String fen) {
    _requestedFen = fen;
    enable(fen);
    _client.startAnalysis(fen: fen, multipv: _state.multipv);
  }

  void updatePosition(String fen) {
    if (!_state.enabled) {
      return;
    }

    _setState(
      _state.copyWithAnalysisData(
        enabled: true,
        connection: AnalysisConnectionState.analyzing,
        currentFen: fen,
        depth: null,
        elapsedMs: null,
        nodes: null,
        nps: null,
        lines: const [],
        scoreHistory: const [],
        errorText: null,
      ),
    );
    _requestedFen = fen;
    _client.updatePosition(fen: fen);
  }

  void stopAnalysis() {
    _client.stopAnalysis();
    disable(keepAnalysisData: true);
  }

  bool get canPonder => _client is PonderCapableAnalysisClient;

  void startPonder(String fen) {
    final client = _client;
    if (client is! PonderCapableAnalysisClient) {
      return;
    }
    client.startPonder(fen: fen, multipv: _state.multipv);
    _setState(
      _state.clearAnalysisData(
        enabled: false,
        connection: AnalysisConnectionState.ready,
      ),
    );
  }

  void ponderHit(String fen) {
    final client = _client;
    if (client is! PonderCapableAnalysisClient) {
      return;
    }
    _requestedFen = fen;
    client.ponderHit(fen: fen);
    _setState(
      _state.copyWithAnalysisData(
        enabled: true,
        connection: AnalysisConnectionState.analyzing,
        currentFen: fen,
        depth: null,
        elapsedMs: null,
        nodes: null,
        nps: null,
        lines: const [],
        scoreHistory: const [],
        errorText: null,
      ),
    );
  }

  void stopPonder() {
    final client = _client;
    if (client is PonderCapableAnalysisClient) {
      client.stopPonder();
    }
  }

  void dismissError() {
    if (_state.errorText == null) {
      return;
    }
    _setState(_state.clearErrorText());
  }

  void showTerminalResult({
    required String fen,
    required String message,
    required int scoreCp,
  }) {
    _setState(
      _state.copyWithAnalysisData(
        enabled: false,
        connection: AnalysisConnectionState.ready,
        currentFen: fen,
        depth: null,
        elapsedMs: null,
        nodes: null,
        nps: null,
        lines: const [],
        scoreHistory: const [],
        errorText: null,
        terminalMessage: message,
        terminalScoreCp: scoreCp,
      ),
    );
  }

  void handleServerMessage(ServerMessage message) {
    switch (message) {
      case AnalysisStateMessage():
        _handleAnalysisState(message);
      case AnalysisUpdate():
        _handleAnalysisUpdate(message);
      case AnalysisError():
        final isAuthError = _isAuthError(message);
        if (isAuthError) {
          _connected = false;
        }
        _setState(
          _state.copyWith(
            enabled: isAuthError ? false : _state.enabled,
            connection: AnalysisConnectionState.error,
            errorText: _friendlyAnalysisErrorMessage(message),
          ),
        );
      case AnalysisQueued():
        _setState(
          _state
              .copyWith(
                enabled: true,
                connection: AnalysisConnectionState.queued,
                queuePosition: message.position,
                queueMax: message.maxQueue,
              )
              .clearErrorText(),
        );
    }
  }

  void _handleAnalysisState(AnalysisStateMessage message) {
    _setState(
      _state.copyWith(
        enabled: message.active,
        connection: message.active
            ? AnalysisConnectionState.analyzing
            : AnalysisConnectionState.ready,
        currentFen: message.fen ?? _state.currentFen,
        multipv: message.multipv ?? _state.multipv,
        queuePosition: null,
        queueMax: null,
      ),
    );
  }

  void _handleAnalysisUpdate(AnalysisUpdate message) {
    final requestedFen = _requestedFen;
    if (requestedFen != null && message.fen != requestedFen) {
      return;
    }

    final lines = _normalizeMateScores(
      message.lines.map(MoveLine.fromDto).toList(growable: false),
      message.fen,
    );

    _setState(
      _state.copyWithAnalysisData(
        enabled: true,
        connection: AnalysisConnectionState.analyzing,
        currentFen: message.fen,
        depth: message.maxDepth,
        elapsedMs: message.elapsedMs,
        nodes: message.nodes,
        nps: message.nps,
        lines: lines,
        scoreHistory: _nextScoreHistory(lines, message.elapsedMs),
        errorText: null,
      ),
    );
  }

  static List<MoveLine> _normalizeMateScores(List<MoveLine> lines, String fen) {
    final sideToMove = _sideToMoveFromFen(fen);
    if (sideToMove != SideToMove.black) {
      return lines;
    }

    return [
      for (final line in lines)
        if (line.mate case final mate?)
          MoveLine(
            multipv: line.multipv,
            depth: line.depth,
            scoreCp: line.scoreCp,
            mate: -mate,
            pv: line.pv,
            pvCn: line.pvCn,
            arrows: line.arrows,
            raw: line.raw,
          )
        else
          line,
    ];
  }

  static SideToMove? _sideToMoveFromFen(String fen) {
    try {
      return FenCodec.parse(fen).sideToMove;
    } on FormatException {
      return null;
    }
  }

  List<ScoreHistoryPoint> _nextScoreHistory(
    List<MoveLine> lines,
    int elapsedMs,
  ) {
    final bestLine = _bestScoredLine(lines);
    if (bestLine == null) {
      return _state.scoreHistory;
    }

    final nextHistory = [
      ..._state.scoreHistory,
      ScoreHistoryPoint(
        depth: bestLine.depth,
        elapsedMs: elapsedMs,
        scoreCp: _scoreCpForTrend(bestLine),
        mate: bestLine.mate,
      ),
    ];

    if (nextHistory.length <= _maxScoreHistoryPoints) {
      return nextHistory;
    }
    return nextHistory.sublist(nextHistory.length - _maxScoreHistoryPoints);
  }

  static MoveLine? _bestScoredLine(List<MoveLine> lines) {
    for (final line in lines) {
      if (line.multipv == 1 && _hasScore(line)) {
        return line;
      }
    }
    for (final line in lines) {
      if (_hasScore(line)) {
        return line;
      }
    }
    return null;
  }

  static bool _hasScore(MoveLine line) {
    return line.scoreCp != null || line.mate != null;
  }

  static int _scoreCpForTrend(MoveLine line) {
    if (line.scoreCp case final scoreCp?) {
      return scoreCp;
    }
    final mate = line.mate ?? 0;
    return scoreCpForMate(mate);
  }

  void _handleClientError(Object error) {
    _setState(
      _state.copyWith(
        connection: AnalysisConnectionState.error,
        errorText: _friendlyClientErrorMessage(error),
      ),
    );
  }

  static bool _isAuthError(AnalysisError message) {
    return message.code == 'AUTH_REQUIRED' ||
        message.message == 'Unauthorized websocket client';
  }

  static String _friendlyAnalysisErrorMessage(AnalysisError message) {
    if (_isAuthError(message)) {
      return '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置';
    }
    final localEngineMessage = _friendlyLocalEngineErrorMessage(
      message.message,
    );
    if (localEngineMessage != null) {
      return localEngineMessage;
    }
    return message.message;
  }

  static String _friendlyClientErrorMessage(Object error) {
    final message = error.toString();
    final localEngineMessage = _friendlyLocalEngineErrorMessage(message);
    if (localEngineMessage != null) {
      return localEngineMessage;
    }
    if (message.contains('Unauthorized websocket client') ||
        message.contains('AUTH_REQUIRED')) {
      return '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置';
    }
    return message;
  }

  static String? _friendlyLocalEngineErrorMessage(String message) {
    if (message.contains('请先下载本地引擎权重')) {
      return '本地引擎启动失败：请先下载本地引擎权重';
    }
    if (message.contains('未找到内置本地引擎')) {
      return '本地引擎启动失败：未找到内置本地引擎';
    }
    if (message.contains('无法设置本地引擎执行权限')) {
      return '本地引擎启动失败：无法设置本地引擎执行权限';
    }
    if (message.contains('当前设备 ABI 暂不支持本地引擎')) {
      return '本地引擎启动失败：当前设备 ABI 暂不支持本地引擎';
    }
    if (message.contains('/data/user/') && message.contains('本地')) {
      return '本地引擎启动失败';
    }
    return null;
  }

  void _setState(AnalysisState nextState) {
    _state = nextState;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_clientSubscription?.cancel());
    unawaited(_client.close());
    super.dispose();
  }
}
