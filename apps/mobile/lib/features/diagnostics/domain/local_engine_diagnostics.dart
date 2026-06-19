import 'dart:async';
import 'dart:io';

import '../../analysis/data/local_analysis_client.dart';
import '../../analysis/data/local_engine_runtime.dart';

enum LocalEngineDiagnosticLevel { ok, fail }

class LocalEngineDiagnosticStep {
  const LocalEngineDiagnosticStep({
    required this.title,
    required this.level,
    required this.message,
  });

  final String title;
  final LocalEngineDiagnosticLevel level;
  final String message;
}

class LocalEngineDiagnosticReport {
  const LocalEngineDiagnosticReport({
    required this.summary,
    required this.steps,
    this.paths,
  });

  final LocalEngineDiagnosticLevel summary;
  final List<LocalEngineDiagnosticStep> steps;
  final LocalEnginePaths? paths;
}

class LocalEngineDiagnosticsRunner {
  const LocalEngineDiagnosticsRunner({
    LocalEngineRuntime? runtime,
    UciProcessStarter processStarter = startUciProcess,
    LocalEngineAnalysisSettings settings = const LocalEngineAnalysisSettings(
      threads: 1,
      hashMb: 64,
      moveTimeSeconds: 2,
      maxDepth: 16,
    ),
    Duration timeout = const Duration(seconds: 8),
  }) : _runtime = runtime,
       _processStarter = processStarter,
       _settings = settings,
       _timeout = timeout;

  final LocalEngineRuntime? _runtime;
  final UciProcessStarter _processStarter;
  final LocalEngineAnalysisSettings _settings;
  final Duration _timeout;

  Future<LocalEngineDiagnosticReport> run() async {
    final steps = <LocalEngineDiagnosticStep>[];
    LocalEnginePaths? paths;
    UciProcess? process;
    StreamSubscription<String>? stdoutSubscription;
    StreamSubscription<String>? stderrSubscription;

    try {
      final runtime = _runtime ?? AssetLocalEngineRuntime();
      paths = await runtime.prepare().timeout(_timeout);
      steps.add(
        LocalEngineDiagnosticStep(
          title: '引擎路径',
          level: await File(paths.executablePath).exists()
              ? LocalEngineDiagnosticLevel.ok
              : LocalEngineDiagnosticLevel.fail,
          message: paths.executablePath,
        ),
      );
      steps.add(
        LocalEngineDiagnosticStep(
          title: 'NNUE 权重',
          level: await File(paths.nnuePath).exists()
              ? LocalEngineDiagnosticLevel.ok
              : LocalEngineDiagnosticLevel.fail,
          message: paths.nnuePath,
        ),
      );

      if (steps.any((step) => step.level == LocalEngineDiagnosticLevel.fail)) {
        return _report(steps, paths);
      }

      process = await _processStarter(
        paths.executablePath,
        workingDirectory: paths.workingDirectory,
      ).timeout(_timeout);
      final stdoutLines = StreamController<String>.broadcast();
      final stderrLines = <String>[];
      stdoutSubscription = process.stdoutLines.listen(stdoutLines.add);
      stderrSubscription = process.stderrLines.listen(stderrLines.add);

      process.writeLine('uci');
      await stdoutLines.stream
          .firstWhere((line) => line.trim() == 'uciok')
          .timeout(_timeout);
      process.writeLine('setoption name EvalFile value ${paths.nnuePath}');
      process.writeLine('setoption name Threads value ${_settings.threads}');
      process.writeLine('setoption name Hash value ${_settings.hashMb}');
      process.writeLine('setoption name Ponder value ${_settings.ponder}');
      process.writeLine('isready');
      await stdoutLines.stream
          .firstWhere((line) => line.trim() == 'readyok')
          .timeout(_timeout);
      steps.add(
        const LocalEngineDiagnosticStep(
          title: 'UCI 握手',
          level: LocalEngineDiagnosticLevel.ok,
          message: '已收到 uciok 和 readyok',
        ),
      );

      if (stderrLines.isNotEmpty) {
        steps.add(
          LocalEngineDiagnosticStep(
            title: 'stderr',
            level: LocalEngineDiagnosticLevel.fail,
            message: stderrLines.join('\n'),
          ),
        );
      }
    } on Object catch (error) {
      steps.add(_failureStepFor(error));
    } finally {
      if (process != null) {
        try {
          process.writeLine('quit');
        } on Object {
          // stdin may already be closed after a failed process start.
        }
        process.kill();
      }
      await stdoutSubscription?.cancel();
      await stderrSubscription?.cancel();
    }

    return _report(steps, paths);
  }

  LocalEngineDiagnosticReport _report(
    List<LocalEngineDiagnosticStep> steps,
    LocalEnginePaths? paths,
  ) {
    return LocalEngineDiagnosticReport(
      summary:
          steps.any((step) => step.level == LocalEngineDiagnosticLevel.fail)
          ? LocalEngineDiagnosticLevel.fail
          : LocalEngineDiagnosticLevel.ok,
      steps: List.unmodifiable(steps),
      paths: paths,
    );
  }

  LocalEngineDiagnosticStep _failureStepFor(Object error) {
    final message = error.toString();
    if (error is LocalEngineRuntimeException &&
        message.contains('请先下载本地引擎权重')) {
      return LocalEngineDiagnosticStep(
        title: 'NNUE 权重',
        level: LocalEngineDiagnosticLevel.fail,
        message: message,
      );
    }
    return LocalEngineDiagnosticStep(
      title: '本地引擎诊断',
      level: LocalEngineDiagnosticLevel.fail,
      message: message,
    );
  }
}
