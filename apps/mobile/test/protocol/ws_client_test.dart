import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  group('AnalysisWsClient', () {
    late StreamController<dynamic> inbound;
    late StreamController<dynamic> outbound;
    late StreamSubscription<dynamic> outboundSubscription;
    late List<Map<String, dynamic>> sentMessages;

    setUp(() {
      inbound = StreamController<dynamic>.broadcast();
      outbound = StreamController<dynamic>.broadcast();
      sentMessages = <Map<String, dynamic>>[];
      outboundSubscription = outbound.stream.listen((event) {
        sentMessages.add(jsonDecode(event as String) as Map<String, dynamic>);
      });
    });

    tearDown(() async {
      await outboundSubscription.cancel();
      await inbound.close();
      await outbound.close();
    });

    WebSocketChannel fakeChannel(Uri _) {
      return _FakeWebSocketChannel(
        inbound.stream,
        _FakeWebSocketSink(outbound.sink),
      );
    }

    test('sends hello on connect and command messages afterward', () async {
      final client = AnalysisWsClient(channelFactory: fakeChannel);

      client.connect(
        Uri.parse('ws://localhost:3000/analysis'),
        accessKey: 'secret',
      );
      client.startAnalysis(fen: '9/9/9/9/9/9/9/9/9/9 w', multipv: 2);
      client.updatePosition(fen: '9/9/9/9/9/9/9/9/9/9 b');
      client.stopAnalysis();

      await pumpEventQueue();

      expect(sentMessages, [
        {'type': 'hello', 'accessKey': 'secret'},
        {
          'type': 'start_analysis',
          'fen': '9/9/9/9/9/9/9/9/9/9 w',
          'multipv': 2,
        },
        {'type': 'update_position', 'fen': '9/9/9/9/9/9/9/9/9/9 b'},
        {'type': 'stop_analysis'},
      ]);

      await client.close();
    });

    test('optionally includes clientVersion in hello', () async {
      final client = AnalysisWsClient(channelFactory: fakeChannel);

      client.connect(
        Uri.parse('ws://localhost:3000/analysis'),
        accessKey: 'secret',
        clientVersion: '0.1.0',
      );

      await pumpEventQueue();

      expect(sentMessages.single, {
        'type': 'hello',
        'accessKey': 'secret',
        'clientVersion': '0.1.0',
      });

      await client.close();
    });

    test('decodes inbound JSON to broadcast server messages', () async {
      final client = AnalysisWsClient(channelFactory: fakeChannel);
      client.connect(
        Uri.parse('ws://localhost:3000/analysis'),
        accessKey: 'secret',
      );

      final firstListener = expectLater(
        client.messages,
        emits(isA<AnalysisStateMessage>()),
      );
      final secondListener = expectLater(
        client.messages,
        emits(isA<AnalysisStateMessage>()),
      );

      inbound.add(
        jsonEncode({'type': 'analysis_state', 'active': false, 'multipv': 1}),
      );

      await firstListener;
      await secondListener;
      await client.close();
    });

    test('throws StateError when sending before connect', () {
      final client = AnalysisWsClient(channelFactory: fakeChannel);

      expect(
        () => client.updatePosition(fen: '9/9/9/9/9/9/9/9/9/9 w'),
        throwsStateError,
      );
    });
  });
}

class _FakeWebSocketChannel implements WebSocketChannel {
  _FakeWebSocketChannel(this.stream, this.sink);

  @override
  final Stream<dynamic> stream;

  @override
  final WebSocketSink sink;

  @override
  int? get closeCode => null;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready => Future<void>.value();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWebSocketSink implements WebSocketSink {
  _FakeWebSocketSink(this._sink);

  final StreamSink<dynamic> _sink;

  @override
  void add(dynamic event) => _sink.add(event);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _sink.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<dynamic> stream) => _sink.addStream(stream);

  @override
  Future<void> close([int? closeCode, String? closeReason]) => _sink.close();

  @override
  Future<void> get done => _sink.done;
}
