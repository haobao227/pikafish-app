import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';

class AnalysisController extends ChangeNotifier {
  AnalysisController({AnalysisClient? client})
    : _client = client ?? AnalysisWsClient();

  final AnalysisClient _client;
  StreamSubscription<ServerMessage>? _clientSubscription;
  var _connected = false;
  AnalysisState _state = AnalysisState.initial();

  AnalysisState get state => _state;

  void setMultipv(int multipv) {
    RangeError.checkValueInInterval(multipv, 1, 3, 'multipv');
    _setState(_state.copyWith(multipv: multipv));
  }

  void enable(String fen) {
    _setState(
      _state
          .copyWith(
            enabled: true,
            connection: AnalysisConnectionState.analyzing,
            currentFen: fen,
          )
          .clearErrorText(),
    );
  }

  void disable() {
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
    enable(fen);
    _client.startAnalysis(fen: fen, multipv: _state.multipv);
  }

  void updatePosition(String fen) {
    if (!_state.enabled) {
      return;
    }

    _setState(
      _state.copyWith(
        connection: AnalysisConnectionState.analyzing,
        currentFen: fen,
      ),
    );
    _client.updatePosition(fen: fen);
  }

  void stopAnalysis() {
    _client.stopAnalysis();
    disable();
  }

  void handleServerMessage(ServerMessage message) {
    switch (message) {
      case AnalysisStateMessage():
        _handleAnalysisState(message);
      case AnalysisUpdate():
        _handleAnalysisUpdate(message);
      case AnalysisError():
        _setState(
          _state.copyWith(
            connection: AnalysisConnectionState.error,
            errorText: message.message,
          ),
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
      ),
    );
  }

  void _handleAnalysisUpdate(AnalysisUpdate message) {
    _setState(
      _state.copyWithAnalysisData(
        enabled: true,
        connection: AnalysisConnectionState.analyzing,
        currentFen: message.fen,
        depth: message.maxDepth,
        elapsedMs: message.elapsedMs,
        nodes: message.nodes,
        nps: message.nps,
        lines: message.lines.map(MoveLine.fromDto).toList(growable: false),
        errorText: null,
      ),
    );
  }

  void _handleClientError(Object error) {
    _setState(
      _state.copyWith(
        connection: AnalysisConnectionState.error,
        errorText: error.toString(),
      ),
    );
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
