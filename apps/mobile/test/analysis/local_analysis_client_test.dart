import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/features/analysis/data/local_analysis_client.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_runtime.dart';

void main() {
  group('LocalAnalysisClient', () {
    test(
      'starts UCI, configures options, and sends bounded go commands',
      () async {
        final process = _FakeUciProcess();
        final client = LocalAnalysisClient(
          runtime: const _FakeRuntime(),
          processStarter: (_, {required workingDirectory}) async => process,
          settings: const LocalEngineAnalysisSettings(
            threads: 2,
            hashMb: 32,
            moveTimeSeconds: 2,
            maxDepth: 16,
            ponder: true,
          ),
        );
        addTearDown(client.close);

        final connectFuture = client.connect(
          Uri.parse('local://pikafish'),
          accessKey: '',
        );

        await pumpEventQueue();
        expect(process.commands, ['uci']);

        process.emitStdout('uciok');
        await pumpEventQueue();
        expect(process.commands, [
          'uci',
          'setoption name EvalFile value /tmp/pikafish.nnue',
          'setoption name Threads value 2',
          'setoption name Hash value 32',
          'setoption name Ponder value true',
          'isready',
        ]);

        process.emitStdout('readyok');
        await connectFuture;

        client.startAnalysis(fen: _startFen, multipv: 2);

        expect(process.commands.sublist(6), [
          'stop',
          'setoption name MultiPV value 2',
          'position fen $_startFen',
          'go depth 16 movetime 2000',
        ]);
      },
    );

    test('emits analysis updates parsed from UCI info lines', () async {
      final process = _FakeUciProcess();
      final client = LocalAnalysisClient(
        runtime: const _FakeRuntime(),
        processStarter: (_, {required workingDirectory}) async => process,
        settings: const LocalEngineAnalysisSettings(
          threads: 1,
          hashMb: 16,
          moveTimeSeconds: 0,
          maxDepth: 12,
        ),
      );
      addTearDown(client.close);

      final messages = <ServerMessage>[];
      final subscription = client.messages.listen(messages.add);
      addTearDown(subscription.cancel);

      final connectFuture = client.connect(
        Uri.parse('local://pikafish'),
        accessKey: '',
      );
      await pumpEventQueue();
      process.emitStdout('uciok');
      await pumpEventQueue();
      process.emitStdout('readyok');
      await connectFuture;

      client.startAnalysis(fen: _startFen, multipv: 1);
      process.emitStdout(
        'info depth 12 multipv 1 score cp 36 nodes 1000 nps 500 time 200 pv h2e2 h9g7',
      );
      await pumpEventQueue();

      final update = messages.whereType<AnalysisUpdate>().single;
      expect(update.fen, _startFen);
      expect(update.maxDepth, 12);
      expect(update.elapsedMs, 200);
      expect(update.nodes, 1000);
      expect(update.nps, 500);
      expect(update.lines.single.scoreCp, 36);
      expect(update.lines.single.pv, ['h2e2', 'h9g7']);
      expect(update.lines.single.pvCn, ['炮二平五', '马8进7']);
      expect(update.lines.single.arrows.single.from, 'h2');
      expect(update.lines.single.arrows.single.to, 'e2');
    });

    test(
      'restarts search when position changes and closes the process',
      () async {
        final process = _FakeUciProcess();
        final client = LocalAnalysisClient(
          runtime: const _FakeRuntime(),
          processStarter: (_, {required workingDirectory}) async => process,
          settings: const LocalEngineAnalysisSettings(
            threads: 1,
            hashMb: 16,
            moveTimeSeconds: 0,
            maxDepth: 0,
          ),
        );

        final connectFuture = client.connect(
          Uri.parse('local://pikafish'),
          accessKey: '',
        );
        await pumpEventQueue();
        process.emitStdout('uciok');
        await pumpEventQueue();
        process.emitStdout('readyok');
        await connectFuture;

        client.startAnalysis(fen: _startFen, multipv: 1);
        client.updatePosition(fen: _blackTurnFen);
        await client.close();

        expect(process.commands, contains('go infinite'));
        expect(process.commands, contains('position fen $_blackTurnFen'));
        expect(process.commands.last, 'quit');
        expect(process.killed, isTrue);
      },
    );

    test('starts silent ponder and activates it on ponder hit', () async {
      final process = _FakeUciProcess();
      final client = LocalAnalysisClient(
        runtime: const _FakeRuntime(),
        processStarter: (_, {required workingDirectory}) async => process,
        settings: const LocalEngineAnalysisSettings(
          threads: 1,
          hashMb: 16,
          moveTimeSeconds: 2,
          maxDepth: 12,
          ponder: true,
        ),
      );
      addTearDown(client.close);

      final messages = <ServerMessage>[];
      final subscription = client.messages.listen(messages.add);
      addTearDown(subscription.cancel);

      final connectFuture = client.connect(
        Uri.parse('local://pikafish'),
        accessKey: '',
      );
      await pumpEventQueue();
      process.emitStdout('uciok');
      await pumpEventQueue();
      process.emitStdout('readyok');
      await connectFuture;

      client.startPonder(fen: _blackTurnFen, multipv: 1);

      expect(process.commands.sublist(6), [
        'stop',
        'setoption name MultiPV value 1',
        'position fen $_blackTurnFen',
        'go ponder',
      ]);

      process.emitStdout(
        'info depth 8 multipv 1 score cp 20 nodes 500 nps 250 time 100 pv b7e7',
      );
      await pumpEventQueue();

      expect(messages.whereType<AnalysisUpdate>(), isEmpty);

      client.ponderHit(fen: _blackTurnFen);
      await pumpEventQueue();

      expect(process.commands.last, 'ponderhit');
      expect(messages.whereType<AnalysisStateMessage>().single.active, isTrue);
      expect(messages.whereType<AnalysisUpdate>().single.fen, _blackTurnFen);
    });

    test('stops silent ponder without emitting active analysis', () async {
      final process = _FakeUciProcess();
      final client = LocalAnalysisClient(
        runtime: const _FakeRuntime(),
        processStarter: (_, {required workingDirectory}) async => process,
        settings: const LocalEngineAnalysisSettings(
          threads: 1,
          hashMb: 16,
          moveTimeSeconds: 2,
          maxDepth: 12,
          ponder: true,
        ),
      );
      addTearDown(client.close);

      final messages = <ServerMessage>[];
      final subscription = client.messages.listen(messages.add);
      addTearDown(subscription.cancel);

      final connectFuture = client.connect(
        Uri.parse('local://pikafish'),
        accessKey: '',
      );
      await pumpEventQueue();
      process.emitStdout('uciok');
      await pumpEventQueue();
      process.emitStdout('readyok');
      await connectFuture;

      client.startPonder(fen: _blackTurnFen, multipv: 1);
      client.stopPonder();

      expect(process.commands.sublist(6), [
        'stop',
        'setoption name MultiPV value 1',
        'position fen $_blackTurnFen',
        'go ponder',
        'stop',
      ]);
      expect(messages, isEmpty);
    });
  });
}

const _startFen =
    'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
const _blackTurnFen =
    'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR b';

class _FakeRuntime implements LocalEngineRuntime {
  const _FakeRuntime();

  @override
  Future<LocalEnginePaths> prepare() async {
    return const LocalEnginePaths(
      executablePath: '/tmp/pikafish',
      nnuePath: '/tmp/pikafish.nnue',
      workingDirectory: '/tmp',
    );
  }
}

class _FakeUciProcess implements UciProcess {
  final commands = <String>[];
  final _stdout = StreamController<String>.broadcast();
  final _stderr = StreamController<String>.broadcast();
  final _exitCode = Completer<int>();
  var killed = false;

  @override
  Stream<String> get stdoutLines => _stdout.stream;

  @override
  Stream<String> get stderrLines => _stderr.stream;

  @override
  Future<int> get exitCode => _exitCode.future;

  @override
  void writeLine(String line) {
    commands.add(line);
  }

  void emitStdout(String line) {
    _stdout.add(line);
  }

  @override
  bool kill() {
    killed = true;
    if (!_exitCode.isCompleted) {
      _exitCode.complete(0);
    }
    unawaited(_stdout.close());
    unawaited(_stderr.close());
    return true;
  }
}
