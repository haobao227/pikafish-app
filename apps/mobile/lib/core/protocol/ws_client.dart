import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'messages.dart';

typedef WebSocketChannelFactory = WebSocketChannel Function(Uri uri);

abstract interface class AnalysisClient {
  Stream<ServerMessage> get messages;

  Future<void> connect(Uri uri, {required String accessKey});

  void startAnalysis({required String fen, required int multipv});

  void updatePosition({required String fen});

  void stopAnalysis();

  Future<void> close();
}

abstract interface class PonderCapableAnalysisClient implements AnalysisClient {
  void startPonder({required String fen, required int multipv});

  void ponderHit({required String fen});

  void stopPonder();
}

class AnalysisWsClient implements PonderCapableAnalysisClient {
  AnalysisWsClient({WebSocketChannelFactory? channelFactory})
    : _channelFactory = channelFactory ?? WebSocketChannel.connect;

  final WebSocketChannelFactory _channelFactory;
  final _messagesController = StreamController<ServerMessage>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  var _closed = false;

  @override
  Stream<ServerMessage> get messages => _messagesController.stream;

  @override
  Future<void> connect(Uri uri, {required String accessKey}) async {
    if (_closed) {
      throw StateError('AnalysisWsClient is closed');
    }
    if (_channel != null) {
      throw StateError('AnalysisWsClient is already connected');
    }

    final channel = _channelFactory(uri);
    _channel = channel;
    final subscription = channel.stream.listen(
      _handleInbound,
      onError: _messagesController.addError,
      onDone: _handleRemoteDone,
    );
    _subscription = subscription;

    try {
      await channel.ready;
    } on Object {
      var shouldDispose = false;
      if (identical(_channel, channel)) {
        _channel = null;
        shouldDispose = true;
      }
      if (identical(_subscription, subscription)) {
        _subscription = null;
        shouldDispose = true;
      }
      if (shouldDispose) {
        await subscription.cancel();
        await channel.sink.close();
      }
      rethrow;
    }

    if (_closed || !identical(_channel, channel)) {
      throw StateError('AnalysisWsClient disconnected before it was ready');
    }

    final hello = <String, dynamic>{
      'type': 'hello',
      'accessKey': accessKey,
      'userKey': accessKey,
    };
    send(hello);
  }

  @override
  void startAnalysis({required String fen, required int multipv}) {
    send({'type': 'start_analysis', 'fen': fen, 'multipv': multipv});
  }

  @override
  void updatePosition({required String fen}) {
    send({'type': 'update_position', 'fen': fen});
  }

  @override
  void stopAnalysis() {
    send({'type': 'stop_analysis'});
  }

  @override
  void startPonder({required String fen, required int multipv}) {
    send({'type': 'start_ponder', 'fen': fen, 'multipv': multipv});
  }

  @override
  void ponderHit({required String fen}) {
    send({'type': 'ponderhit', 'fen': fen});
  }

  @override
  void stopPonder() {
    send({'type': 'stop_ponder'});
  }

  void send(Map<String, dynamic> message) {
    final channel = _channel;
    if (channel == null || _closed) {
      throw StateError('AnalysisWsClient is not connected');
    }

    channel.sink.add(jsonEncode(message));
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }

    _closed = true;
    final subscription = _subscription;
    final channel = _channel;
    _subscription = null;
    _channel = null;

    await subscription?.cancel();
    await channel?.sink.close();
    await _messagesController.close();
  }

  void _handleInbound(dynamic event) {
    try {
      final decoded = event is String ? jsonDecode(event) : event;
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object message');
      }

      _messagesController.add(ServerMessage.fromJson(decoded));
    } on Object catch (error, stackTrace) {
      _messagesController.addError(error, stackTrace);
    }
  }

  void _handleRemoteDone() {
    if (!_closed) {
      _subscription = null;
      _channel = null;
    }
  }
}
