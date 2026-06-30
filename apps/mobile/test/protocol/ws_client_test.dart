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

      await client.connect(
        Uri.parse('ws://localhost:3000/analysis'),
        accessKey: 'secret',
      );
      client.startAnalysis(fen: '9/9/9/9/9/9/9/9/9/9 w', multipv: 2);
      client.updatePosition(fen: '9/9/9/9/9/9/9/9/9/9 b');
      client.startPonder(fen: '9/9/9/9/9/9/9/9/9/9 w', multipv: 2);
      client.ponderHit(fen: '9/9/9/9/9/9/9/9/9/9 b');
      client.stopPonder();
      client.stopAnalysis();

      await pumpEventQueue();

      expect(sentMessages, [
        {'type': 'hello', 'accessKey': 'secret', 'userKey': 'secret'},
        {
          'type': 'start_analysis',
          'fen': '9/9/9/9/9/9/9/9/9/9 w',
          'multipv': 2,
        },
        {'type': 'update_position', 'fen': '9/9/9/9/9/9/9/9/9/9 b'},
        {'type': 'start_ponder', 'fen': '9/9/9/9/9/9/9/9/9/9 w', 'multipv': 2},
        {'type': 'ponderhit', 'fen': '9/9/9/9/9/9/9/9/9/9 b'},
        {'type': 'stop_ponder'},
        {'type': 'stop_analysis'},
      ]);

      await client.close();
    });

    test('decodes inbound JSON to broadcast server messages', () async {
      final client = AnalysisWsClient(channelFactory: fakeChannel);
      await client.connect(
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

    test('does not send hello until channel ready completes', () async {
      final ready = Completer<void>();
      final client = AnalysisWsClient(
        channelFactory: (_) => _FakeWebSocketChannel(
          inbound.stream,
          _FakeWebSocketSink(outbound.sink),
          ready: ready.future,
        ),
      );

      final connect = client.connect(
        Uri.parse('ws://localhost:3000/analysis'),
        accessKey: 'secret',
      );
      await pumpEventQueue();

      expect(sentMessages, isEmpty);

      ready.complete();
      await connect;
      await pumpEventQueue();

      expect(sentMessages, [
        {'type': 'hello', 'accessKey': 'secret', 'userKey': 'secret'},
      ]);

      await client.close();
    });

    test('cleans up failed ready connections before reconnecting', () async {
      final failedInbound = StreamController<dynamic>.broadcast();
      final failedOutbound = StreamController<dynamic>.broadcast();
      final successfulInbound = StreamController<dynamic>.broadcast();
      final failedSink = _FakeWebSocketSink(failedOutbound.sink);
      final readyError = StateError('ready failed');
      var connectionCount = 0;
      final client = AnalysisWsClient(
        channelFactory: (_) {
          connectionCount += 1;
          if (connectionCount == 1) {
            return _FakeWebSocketChannel(
              failedInbound.stream,
              failedSink,
              ready: Future<void>.error(readyError),
            );
          }
          return _FakeWebSocketChannel(
            successfulInbound.stream,
            _FakeWebSocketSink(outbound.sink),
          );
        },
      );
      final receivedMessages = <ServerMessage>[];
      final messageSubscription = client.messages.listen(receivedMessages.add);

      await expectLater(
        client.connect(
          Uri.parse('ws://localhost:3000/analysis'),
          accessKey: 'first',
        ),
        throwsA(same(readyError)),
      );

      failedInbound.add(
        jsonEncode({'type': 'analysis_state', 'active': false, 'multipv': 1}),
      );
      await pumpEventQueue();

      expect(failedSink.closeCount, 1);
      expect(receivedMessages, isEmpty);

      await client.connect(
        Uri.parse('ws://localhost:3000/analysis'),
        accessKey: 'second',
      );
      await pumpEventQueue();

      expect(sentMessages, [
        {'type': 'hello', 'accessKey': 'second', 'userKey': 'second'},
      ]);

      await messageSubscription.cancel();
      await client.close();
      await failedInbound.close();
      await failedOutbound.close();
      await successfulInbound.close();
    });

    test(
      'can reconnect after remote close using the same message stream',
      () async {
        final firstInbound = StreamController<dynamic>.broadcast();
        final firstOutbound = StreamController<dynamic>.broadcast();
        final secondInbound = StreamController<dynamic>.broadcast();
        final secondOutbound = StreamController<dynamic>.broadcast();
        final sent = <Map<String, dynamic>>[];
        final subscriptions = <StreamSubscription<dynamic>>[
          firstOutbound.stream.listen((event) {
            sent.add(jsonDecode(event as String) as Map<String, dynamic>);
          }),
          secondOutbound.stream.listen((event) {
            sent.add(jsonDecode(event as String) as Map<String, dynamic>);
          }),
        ];
        var connectionCount = 0;
        final client = AnalysisWsClient(
          channelFactory: (_) {
            connectionCount += 1;
            if (connectionCount == 1) {
              return _FakeWebSocketChannel(
                firstInbound.stream,
                _FakeWebSocketSink(firstOutbound.sink),
              );
            }
            return _FakeWebSocketChannel(
              secondInbound.stream,
              _FakeWebSocketSink(secondOutbound.sink),
            );
          },
        );
        final receivedMessages = <ServerMessage>[];
        final messageSubscription = client.messages.listen(
          receivedMessages.add,
        );

        await client.connect(
          Uri.parse('ws://localhost:3000/analysis'),
          accessKey: 'first',
        );
        await pumpEventQueue();
        await firstInbound.close();
        await pumpEventQueue();

        await client.connect(
          Uri.parse('ws://localhost:3000/analysis'),
          accessKey: 'second',
        );
        secondInbound.add(
          jsonEncode({'type': 'analysis_state', 'active': false, 'multipv': 1}),
        );
        await pumpEventQueue();

        expect(sent, [
          {'type': 'hello', 'accessKey': 'first', 'userKey': 'first'},
          {'type': 'hello', 'accessKey': 'second', 'userKey': 'second'},
        ]);
        expect(receivedMessages, hasLength(1));

        await messageSubscription.cancel();
        await client.close();
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        await secondInbound.close();
        await firstOutbound.close();
        await secondOutbound.close();
      },
    );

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
  _FakeWebSocketChannel(this.stream, this.sink, {Future<void>? ready})
    : _ready = ready ?? Future<void>.value();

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
  Future<void> get ready => _ready;

  final Future<void> _ready;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWebSocketSink implements WebSocketSink {
  _FakeWebSocketSink(this._sink);

  final StreamSink<dynamic> _sink;
  var closeCount = 0;

  @override
  void add(dynamic event) => _sink.add(event);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _sink.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<dynamic> stream) => _sink.addStream(stream);

  @override
  Future<void> close([int? closeCode, String? closeReason]) {
    closeCount += 1;
    return _sink.close();
  }

  @override
  Future<void> get done => _sink.done;
}
