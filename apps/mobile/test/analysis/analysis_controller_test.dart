import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';
import 'package:pikafish_mobile/features/analysis/application/analysis_controller.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_runtime.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_score.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';

void main() {
  group('AnalysisController', () {
    test(
      'starts disabled, updates multipv, and disables ready with cleared data',
      () {
        final controller = AnalysisController();
        addTearDown(controller.dispose);

        expect(controller.state.enabled, isFalse);
        expect(
          controller.state.connection,
          AnalysisConnectionState.disconnected,
        );
        expect(controller.state.multipv, 3);
        expect(controller.state.currentFen, isNull);

        controller.handleServerMessage(_updateWithMetrics(_fenA));
        controller.handleServerMessage(
          const AnalysisError(message: 'engine died'),
        );

        expect(controller.state.enabled, isTrue);
        expect(controller.state.currentFen, _fenA);
        expect(controller.state.depth, 18);
        expect(controller.state.elapsedMs, 1250);
        expect(controller.state.nodes, 32000);
        expect(controller.state.nps, 25600);
        expect(controller.state.lines, isNotEmpty);
        expect(controller.state.errorText, 'engine died');

        controller.setMultipv(2);
        expect(controller.state.multipv, 2);

        controller.disable();

        expect(controller.state.enabled, isFalse);
        expect(controller.state.connection, AnalysisConnectionState.ready);
        expect(controller.state.currentFen, isNull);
        expect(controller.state.depth, isNull);
        expect(controller.state.elapsedMs, isNull);
        expect(controller.state.nodes, isNull);
        expect(controller.state.nps, isNull);
        expect(controller.state.lines, isEmpty);
        expect(controller.state.errorText, isNull);
      },
    );

    test('enables a fen for analysis', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.enable(_fenA);

      expect(controller.state.enabled, isTrue);
      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.currentFen, _fenA);
    });

    test('rejects multipv values outside one through six', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.setMultipv(6);
      expect(controller.state.multipv, 6);
      expect(() => controller.setMultipv(0), throwsRangeError);
      expect(() => controller.setMultipv(7), throwsRangeError);
    });

    test('notifies listeners when state changes', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() {
        notifications += 1;
      });

      controller.setMultipv(1);

      expect(notifications, 1);
    });

    test('maps analysis updates and exposes immutable lines', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(_updateWithMetrics(_fenB));

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.currentFen, _fenB);
      expect(controller.state.depth, 18);
      expect(controller.state.elapsedMs, 1250);
      expect(controller.state.nodes, 32000);
      expect(controller.state.nps, 25600);
      expect(controller.state.errorText, isNull);
      expect(controller.state.lines, hasLength(1));
      expect(() => controller.state.lines.clear(), throwsUnsupportedError);

      final line = controller.state.lines.single;
      expect(line.multipv, 1);
      expect(line.depth, 18);
      expect(line.scoreCp, -42);
      expect(line.mate, isNull);
      expect(line.pv, ['h2e2']);
      expect(line.pvCn, [_moveCn]);
      expect(line.raw, contains('depth 18'));
      expect(() => line.pv.add('h9h8'), throwsUnsupportedError);
      expect(line.arrows.single.from, 'h2');
      expect(line.arrows.single.to, 'e2');
      expect(line.arrows.single.rank, 1);
      expect(line.arrows.single.color, '#d23f31');
    });

    test('records best score history for trend views', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(_updateWithScore(_fenA, 8, 24, 900));
      controller.handleServerMessage(_updateWithScore(_fenA, 12, 36, 1600));

      expect(controller.state.scoreHistory, hasLength(2));
      expect(controller.state.scoreHistory.first.depth, 8);
      expect(controller.state.scoreHistory.first.scoreCp, 24);
      expect(controller.state.scoreHistory.last.depth, 12);
      expect(controller.state.scoreHistory.last.elapsedMs, 1600);
      expect(
        () => controller.state.scoreHistory.clear(),
        throwsUnsupportedError,
      );

      controller.disable();

      expect(controller.state.scoreHistory, isEmpty);
    });

    test('records mate score history for trend views', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(_updateWithMate(_fenA, 16, 3, 2100));

      expect(controller.state.scoreHistory, hasLength(1));
      expect(controller.state.scoreHistory.single.depth, 16);
      expect(controller.state.scoreHistory.single.elapsedMs, 2100);
      expect(controller.state.scoreHistory.single.mate, 3);
      expect(controller.state.scoreHistory.single.scoreCp, greaterThan(0));
    });

    test('normalizes mate scores to red perspective from fen side', () {
      final blackToMoveController = AnalysisController();
      addTearDown(blackToMoveController.dispose);
      blackToMoveController.handleServerMessage(
        _updateWithMate(_fenB, 16, 1, 2100),
      );

      expect(blackToMoveController.state.lines.single.mate, -1);
      expect(
        blackToMoveController.state.scoreHistory.single.scoreCp,
        -analysisMateWinScoreCp,
      );

      final redToMoveController = AnalysisController();
      addTearDown(redToMoveController.dispose);
      redToMoveController.handleServerMessage(
        _updateWithMate(_fenA, 16, -4, 2100),
      );

      expect(redToMoveController.state.lines.single.mate, -4);
      expect(
        redToMoveController.state.scoreHistory.single.scoreCp,
        -analysisMateWinScoreCp,
      );
    });

    test('maps active and inactive analysis state messages', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(
        AnalysisStateMessage(active: true, fen: _fenA, multipv: 2),
      );

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.currentFen, _fenA);
      expect(controller.state.multipv, 2);

      controller.handleServerMessage(
        AnalysisStateMessage(active: false, fen: _fenB, multipv: 3),
      );

      expect(controller.state.connection, AnalysisConnectionState.ready);
      expect(controller.state.currentFen, _fenB);
      expect(controller.state.multipv, 3);
    });

    test('maps queued analysis messages', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.enable(_fenA);
      controller.handleServerMessage(
        const AnalysisQueued(position: 2, maxQueue: 20),
      );

      expect(controller.state.enabled, isTrue);
      expect(controller.state.connection, AnalysisConnectionState.queued);
      expect(controller.state.currentFen, _fenA);
      expect(controller.state.queuePosition, 2);
      expect(controller.state.queueMax, 20);

      controller.handleServerMessage(
        AnalysisStateMessage(active: true, fen: _fenA, multipv: 3),
      );

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.queuePosition, isNull);
      expect(controller.state.queueMax, isNull);
    });

    test('stores analysis errors and clears them on the next update', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(_updateWithMetrics(_fenB));
      controller.handleServerMessage(
        const AnalysisError(message: 'engine died'),
      );

      expect(controller.state.connection, AnalysisConnectionState.error);
      expect(controller.state.errorText, 'engine died');
      expect(controller.state.depth, 18);
      expect(controller.state.elapsedMs, 1250);
      expect(controller.state.nodes, 32000);
      expect(controller.state.nps, 25600);
      expect(controller.state.lines, hasLength(1));

      controller.handleServerMessage(
        AnalysisUpdate(
          fen: _fenA,
          maxDepth: 1,
          elapsedMs: 2,
          nodes: null,
          nps: null,
          lines: const [],
        ),
      );

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.errorText, isNull);
      expect(controller.state.depth, 1);
      expect(controller.state.elapsedMs, 2);
      expect(controller.state.nodes, isNull);
      expect(controller.state.nps, isNull);
      expect(controller.state.lines, isEmpty);
    });

    test('localizes auth errors and allows analysis to restart', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.enable(_fenA);
      controller.handleServerMessage(
        const AnalysisError(
          code: 'AUTH_REQUIRED',
          message: 'Unauthorized websocket client',
        ),
      );

      expect(controller.state.enabled, isFalse);
      expect(controller.state.connection, AnalysisConnectionState.error);
      expect(controller.state.currentFen, _fenA);
      expect(controller.state.errorText, '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置');
    });

    test('connects to a client and sends analysis commands', () async {
      final client = _FakeAnalysisClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      await controller.connect(
        Uri.parse('ws://10.0.2.2:8787'),
        accessKey: 'local-test-key',
      );

      expect(client.connectedUri, Uri.parse('ws://10.0.2.2:8787'));
      expect(client.connectedAccessKey, 'local-test-key');
      expect(controller.state.connection, AnalysisConnectionState.ready);

      controller.startAnalysis(_fenA);
      controller.updatePosition(_fenB);
      controller.stopAnalysis();

      expect(client.commands, [
        {'type': 'start_analysis', 'fen': _fenA, 'multipv': 3},
        {'type': 'update_position', 'fen': _fenB},
        {'type': 'stop_analysis'},
      ]);
      expect(controller.state.enabled, isFalse);
    });

    test('stopAnalysis keeps the latest analysis data visible', () {
      final client = _FakeAnalysisClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      controller.handleServerMessage(_updateWithMetrics(_fenA));

      controller.stopAnalysis();

      expect(client.commands.last, {'type': 'stop_analysis'});
      expect(controller.state.enabled, isFalse);
      expect(controller.state.connection, AnalysisConnectionState.ready);
      expect(controller.state.currentFen, _fenA);
      expect(controller.state.depth, 18);
      expect(controller.state.elapsedMs, 1250);
      expect(controller.state.nodes, 32000);
      expect(controller.state.nps, 25600);
      expect(controller.state.lines, hasLength(1));
      expect(controller.state.lines.single.pvCn, [_moveCn]);
      expect(controller.state.errorText, isNull);
    });

    test('updatePosition clears stale analysis data before next update', () {
      final client = _FakeAnalysisClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      controller.startAnalysis(_fenA);
      controller.handleServerMessage(_updateWithMetrics(_fenA));

      controller.updatePosition(_fenB);

      expect(controller.state.enabled, isTrue);
      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.currentFen, _fenB);
      expect(controller.state.depth, isNull);
      expect(controller.state.elapsedMs, isNull);
      expect(controller.state.nodes, isNull);
      expect(controller.state.nps, isNull);
      expect(controller.state.lines, isEmpty);
      expect(controller.state.errorText, isNull);
    });

    test('ignores stale analysis updates for previous fen after moving', () {
      final client = _FakeAnalysisClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      controller.startAnalysis(_fenA);
      controller.handleServerMessage(_updateWithMetrics(_fenA));
      controller.updatePosition(_fenB);

      controller.handleServerMessage(_updateWithMetrics(_fenA));

      expect(controller.state.currentFen, _fenB);
      expect(controller.state.depth, isNull);
      expect(controller.state.elapsedMs, isNull);
      expect(controller.state.lines, isEmpty);

      controller.handleServerMessage(_updateWithMetrics(_fenB));

      expect(controller.state.currentFen, _fenB);
      expect(controller.state.lines, hasLength(1));
      expect(controller.state.depth, 18);
    });

    test('subscribes to client messages after connecting', () async {
      final client = _FakeAnalysisClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      await controller.connect(
        Uri.parse('ws://10.0.2.2:8787'),
        accessKey: 'local-test-key',
      );

      client.emit(_updateWithMetrics(_fenA));
      await pumpEventQueue();

      expect(controller.state.enabled, isTrue);
      expect(controller.state.currentFen, _fenA);
      expect(controller.state.depth, 18);
      expect(controller.state.lines.single.pvCn, [_moveCn]);
    });

    test('switches analysis clients before reconnecting', () async {
      final onlineClient = _FakeAnalysisClient();
      final localClient = _FakeAnalysisClient();
      final controller = AnalysisController(client: onlineClient);
      addTearDown(controller.dispose);

      await controller.connect(
        Uri.parse('ws://10.0.2.2:8787'),
        accessKey: 'online-key',
      );

      await controller.useClient(localClient);
      await controller.connect(Uri.parse('local://pikafish'), accessKey: '');
      controller.startAnalysis(_fenA);

      expect(onlineClient.closed, isTrue);
      expect(localClient.connectedUri, Uri.parse('local://pikafish'));
      expect(localClient.connectedAccessKey, '');
      expect(localClient.commands.single, {
        'type': 'start_analysis',
        'fen': _fenA,
        'multipv': 3,
      });
    });

    test('routes ponder lifecycle to a ponder-capable client', () async {
      final client = _FakePonderClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      await controller.connect(Uri.parse('local://pikafish'), accessKey: '');

      controller.startPonder(_fenB);

      expect(client.commands.single, {
        'type': 'start_ponder',
        'fen': _fenB,
        'multipv': 3,
      });
      expect(controller.state.enabled, isFalse);

      controller.ponderHit(_fenB);

      expect(client.commands.last, {'type': 'ponderhit', 'fen': _fenB});
      expect(controller.state.enabled, isTrue);
      expect(controller.state.currentFen, _fenB);

      controller.stopPonder();

      expect(client.commands.last, {'type': 'stop_ponder'});
    });

    test('shortens local engine weight path errors for display', () async {
      final client = _FakeAnalysisClient();
      final controller = AnalysisController(client: client);
      addTearDown(controller.dispose);

      await controller.connect(Uri.parse('local://pikafish'), accessKey: '');

      client.emitError(
        const LocalEngineRuntimeException(
          '请先下载本地引擎权重：/data/user/0/com.pikafish.analysis/files/engine-assets/pikafish.nnue',
        ),
      );
      await pumpEventQueue();

      expect(controller.state.errorText, '本地引擎启动失败：请先下载本地引擎权重');
    });
  });

  group('AnalysisState', () {
    test('clearAnalysisData clears nullable analysis fields', () {
      final state = AnalysisState.initial().copyWithAnalysisData(
        currentFen: _fenA,
        depth: 18,
        elapsedMs: 1250,
        nps: 100,
        nodes: 200,
        lines: [_line()],
        errorText: 'stale',
      );

      final cleared = state.clearAnalysisData();

      expect(cleared.currentFen, isNull);
      expect(cleared.depth, isNull);
      expect(cleared.elapsedMs, isNull);
      expect(cleared.nps, isNull);
      expect(cleared.nodes, isNull);
      expect(cleared.lines, isEmpty);
      expect(cleared.errorText, isNull);
    });
  });
}

const _fenA = '9/9/9/9/9/9/9/9/9/9 w';
const _fenB = '9/9/9/9/9/9/9/9/9/9 b';
const _moveCn = '\u70ae\u4e8c\u5e73\u4e94';

AnalysisUpdate _updateWithMetrics(String fen) {
  return AnalysisUpdate(
    fen: fen,
    maxDepth: 18,
    elapsedMs: 1250,
    nodes: 32000,
    nps: 25600,
    lines: [_lineDto()],
  );
}

AnalysisUpdate _updateWithScore(
  String fen,
  int depth,
  int scoreCp,
  int elapsedMs,
) {
  return AnalysisUpdate(
    fen: fen,
    maxDepth: depth,
    elapsedMs: elapsedMs,
    nodes: 32000,
    nps: 25600,
    lines: [
      AnalysisLineDto(
        multipv: 1,
        depth: depth,
        scoreCp: scoreCp,
        pv: const ['h2e2'],
        pvCn: const [_moveCn],
        arrows: const [],
        raw: 'info depth $depth multipv 1 score cp $scoreCp pv h2e2',
      ),
    ],
  );
}

AnalysisUpdate _updateWithMate(String fen, int depth, int mate, int elapsedMs) {
  return AnalysisUpdate(
    fen: fen,
    maxDepth: depth,
    elapsedMs: elapsedMs,
    nodes: 32000,
    nps: 25600,
    lines: [
      AnalysisLineDto(
        multipv: 1,
        depth: depth,
        mate: mate,
        pv: const ['h2e2'],
        pvCn: const [_moveCn],
        arrows: const [],
        raw: 'info depth $depth multipv 1 score mate $mate pv h2e2',
      ),
    ],
  );
}

AnalysisLineDto _lineDto() {
  return AnalysisLineDto(
    multipv: 1,
    depth: 18,
    scoreCp: -42,
    pv: ['h2e2'],
    pvCn: [_moveCn],
    arrows: const [
      AnalysisArrowDto(from: 'h2', to: 'e2', rank: 1, color: '#d23f31'),
    ],
    raw: 'info depth 18 multipv 1 score cp -42 pv h2e2',
  );
}

MoveLine _line() {
  return MoveLine.fromDto(_lineDto());
}

class _FakeAnalysisClient implements AnalysisClient {
  final _messages = StreamController<ServerMessage>.broadcast();
  final commands = <Map<String, dynamic>>[];
  Uri? connectedUri;
  String? connectedAccessKey;
  var closed = false;

  @override
  Stream<ServerMessage> get messages => _messages.stream;

  @override
  Future<void> connect(Uri uri, {required String accessKey}) async {
    connectedUri = uri;
    connectedAccessKey = accessKey;
  }

  @override
  void startAnalysis({required String fen, required int multipv}) {
    commands.add({'type': 'start_analysis', 'fen': fen, 'multipv': multipv});
  }

  @override
  void updatePosition({required String fen}) {
    commands.add({'type': 'update_position', 'fen': fen});
  }

  @override
  void stopAnalysis() {
    commands.add({'type': 'stop_analysis'});
  }

  void emit(ServerMessage message) {
    _messages.add(message);
  }

  void emitError(Object error) {
    _messages.addError(error);
  }

  @override
  Future<void> close() async {
    closed = true;
    await _messages.close();
  }
}

class _FakePonderClient extends _FakeAnalysisClient
    implements PonderCapableAnalysisClient {
  @override
  void startPonder({required String fen, required int multipv}) {
    commands.add({'type': 'start_ponder', 'fen': fen, 'multipv': multipv});
  }

  @override
  void ponderHit({required String fen}) {
    commands.add({'type': 'ponderhit', 'fen': fen});
  }

  @override
  void stopPonder() {
    commands.add({'type': 'stop_ponder'});
  }
}
