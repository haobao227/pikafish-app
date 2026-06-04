import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_runtime.dart';
import 'package:pikafish_mobile/features/diagnostics/domain/local_engine_diagnostics.dart';

void main() {
  group('LocalEngineDiagnosticsRunner', () {
    test('checks local engine paths and UCI handshake', () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'pikafish-diagnostics-test-',
      );
      addTearDown(() => tempRoot.delete(recursive: true));
      final executable = File('${tempRoot.path}/pikafish')
        ..writeAsBytesSync([1]);
      final nnue = File('${tempRoot.path}/pikafish.nnue')
        ..writeAsBytesSync([2]);
      final process = _FakeUciProcess();
      final runner = LocalEngineDiagnosticsRunner(
        runtime: _FakeRuntime(
          executablePath: executable.path,
          nnuePath: nnue.path,
          workingDirectory: tempRoot.path,
        ),
        processStarter: (_, {required workingDirectory}) async => process,
      );

      final reportFuture = runner.run();
      await _waitFor(() => process.commands.isNotEmpty);
      expect(process.commands, ['uci']);

      process.emitStdout('uciok');
      await _waitFor(() => process.commands.length > 1);
      expect(process.commands, [
        'uci',
        'setoption name EvalFile value ${nnue.path}',
        'setoption name Threads value 1',
        'setoption name Hash value 64',
        'setoption name Ponder value false',
        'isready',
      ]);

      process.emitStdout('readyok');
      final report = await reportFuture;

      expect(report.summary, LocalEngineDiagnosticLevel.ok);
      expect(
        report.steps.map((step) => step.level),
        everyElement(LocalEngineDiagnosticLevel.ok),
      );
      expect(report.paths?.executablePath, executable.path);
      expect(report.paths?.nnuePath, nnue.path);
      expect(process.commands.last, 'quit');
      expect(process.killed, isTrue);
    });
  });
}

Future<void> _waitFor(bool Function() condition) async {
  for (var index = 0; index < 20; index += 1) {
    if (condition()) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

class _FakeRuntime implements LocalEngineRuntime {
  const _FakeRuntime({
    required this.executablePath,
    required this.nnuePath,
    required this.workingDirectory,
  });

  final String executablePath;
  final String nnuePath;
  final String workingDirectory;

  @override
  Future<LocalEnginePaths> prepare() async {
    return LocalEnginePaths(
      executablePath: executablePath,
      nnuePath: nnuePath,
      workingDirectory: workingDirectory,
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
