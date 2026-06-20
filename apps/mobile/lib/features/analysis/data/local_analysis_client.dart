import 'dart:async';

import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';

import 'chinese_move_notation.dart';
import 'local_engine_runtime.dart';
import 'uci_info_parser.dart';

class LocalEngineAnalysisSettings {
  const LocalEngineAnalysisSettings({
    required this.threads,
    required this.hashMb,
    required this.moveTimeSeconds,
    required this.maxDepth,
    this.ponder = false,
    this.startupTimeout = const Duration(seconds: 20),
  });

  final int threads;
  final int hashMb;
  final int moveTimeSeconds;
  final int maxDepth;
  final bool ponder;
  final Duration startupTimeout;
}

class LocalAnalysisClient implements PonderCapableAnalysisClient {
  LocalAnalysisClient({
    required this.runtime,
    required this.settings,
    UciProcessStarter processStarter = startUciProcess,
  }) : _processStarter = processStarter;

  final LocalEngineRuntime runtime;
  final LocalEngineAnalysisSettings settings;
  final UciProcessStarter _processStarter;
  final _messagesController = StreamController<ServerMessage>.broadcast();

  UciProcess? _process;
  LocalEnginePaths? _paths;
  StreamSubscription<String>? _stdoutSubscription;
  StreamSubscription<String>? _stderrSubscription;
  Completer<void>? _uciReadyCompleter;
  Completer<void>? _readyOkCompleter;
  _AnalysisAggregator? _aggregator;
  var _closed = false;
  var _connected = false;
  var _pondering = false;
  var _ponderHit = false;

  @override
  Stream<ServerMessage> get messages => _messagesController.stream;

  @override
  Future<void> connect(Uri uri, {required String accessKey}) async {
    if (_closed) {
      throw StateError('LocalAnalysisClient is closed');
    }
    if (_connected) {
      return;
    }

    try {
      final paths = await runtime.prepare();
      final process = await _processStarter(
        paths.executablePath,
        workingDirectory: paths.workingDirectory,
      );
      _paths = paths;
      _process = process;
      _stdoutSubscription = process.stdoutLines.listen(
        _handleStdoutLine,
        onError: _messagesController.addError,
      );
      _stderrSubscription = process.stderrLines.listen(_handleStderrLine);
      unawaited(process.exitCode.then(_handleExitCode));

      _uciReadyCompleter = Completer<void>();
      _writeLine('uci');
      await _uciReadyCompleter!.future.timeout(settings.startupTimeout);

      _readyOkCompleter = Completer<void>();
      _writeLine('setoption name EvalFile value ${paths.nnuePath}');
      _writeLine('setoption name Threads value ${settings.threads}');
      _writeLine('setoption name Hash value ${settings.hashMb}');
      _writeLine('setoption name Ponder value ${settings.ponder}');
      _writeLine('isready');
      await _readyOkCompleter!.future.timeout(settings.startupTimeout);

      _connected = true;
    } on Object {
      await _disposeProcess();
      rethrow;
    }
  }

  @override
  void startAnalysis({required String fen, required int multipv}) {
    _ensureConnected();
    _startSearch(fen: fen, multipv: multipv);
  }

  @override
  void updatePosition({required String fen}) {
    _ensureConnected();
    final multipv = _aggregator?.multipv ?? 1;
    _startSearch(fen: fen, multipv: multipv);
  }

  @override
  void stopAnalysis() {
    if (!_connected || _process == null) {
      return;
    }
    _writeLine('stop');
    _aggregator = null;
    _pondering = false;
    _ponderHit = false;
    _messagesController.add(
      AnalysisStateMessage(active: false, multipv: null, fen: null),
    );
  }

  @override
  void startPonder({required String fen, required int multipv}) {
    _ensureConnected();
    _pondering = true;
    _ponderHit = false;
    _aggregator = _AnalysisAggregator(fen: fen, multipv: multipv);
    _writeLine('stop');
    _writeLine('setoption name MultiPV value $multipv');
    _writeLine('position fen $fen');
    _writeLine('go ponder');
  }

  @override
  void ponderHit({required String fen}) {
    _ensureConnected();
    if (!_pondering || _aggregator == null) {
      return;
    }
    _ponderHit = true;
    _writeLine('ponderhit');
    _messagesController.add(
      AnalysisStateMessage(
        active: true,
        fen: fen,
        multipv: _aggregator?.multipv,
      ),
    );
    if (_aggregator case final aggregator? when aggregator.hasLines) {
      _messagesController.add(aggregator.snapshot());
    }
  }

  @override
  void stopPonder() {
    if (!_connected || _process == null || !_pondering) {
      return;
    }
    _writeLine('stop');
    _aggregator = null;
    _pondering = false;
    _ponderHit = false;
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }

    _closed = true;
    final process = _process;
    if (process != null) {
      try {
        process.writeLine('quit');
      } on Object {
        // Process stdin may already be closed during shutdown.
      }
      process.kill();
    }

    await _stdoutSubscription?.cancel();
    await _stderrSubscription?.cancel();
    await _messagesController.close();
    _process = null;
    _connected = false;
  }

  Future<void> _disposeProcess() async {
    final process = _process;
    if (process != null) {
      process.kill();
    }
    await _stdoutSubscription?.cancel();
    await _stderrSubscription?.cancel();
    _stdoutSubscription = null;
    _stderrSubscription = null;
    _process = null;
    _paths = null;
    _connected = false;
  }

  void _startSearch({required String fen, required int multipv}) {
    _pondering = false;
    _ponderHit = false;
    _aggregator = _AnalysisAggregator(fen: fen, multipv: multipv);
    _writeLine('stop');
    _writeLine('setoption name MultiPV value $multipv');
    _writeLine('position fen $fen');
    _writeLine(_goCommand());
    _messagesController.add(
      AnalysisStateMessage(active: true, fen: fen, multipv: multipv),
    );
  }

  String _goCommand() {
    final tokens = <String>['go'];
    if (settings.maxDepth > 0) {
      tokens.addAll(['depth', '${settings.maxDepth}']);
    }
    if (settings.moveTimeSeconds > 0) {
      tokens.addAll(['movetime', '${settings.moveTimeSeconds * 1000}']);
    }
    if (tokens.length == 1) {
      tokens.add('infinite');
    }
    return tokens.join(' ');
  }

  void _handleStdoutLine(String line) {
    if (line == 'uciok') {
      _complete(_uciReadyCompleter);
      return;
    }
    if (line == 'readyok') {
      _complete(_readyOkCompleter);
      return;
    }

    final info = parseUciInfoLine(line);
    final aggregator = _aggregator;
    if (info == null || aggregator == null || info.pv.isEmpty) {
      return;
    }

    aggregator.accept(info);
    if (_pondering && !_ponderHit) {
      return;
    }
    _messagesController.add(aggregator.snapshot());
  }

  void _handleStderrLine(String line) {
    if (line.trim().isEmpty || _closed) {
      return;
    }
    _messagesController.add(
      AnalysisError(
        code: 'LOCAL_ENGINE_STDERR',
        message: '本地引擎输出错误：$line',
        retryable: false,
      ),
    );
  }

  void _handleExitCode(int exitCode) {
    if (_closed || exitCode == 0) {
      return;
    }
    _messagesController.add(
      AnalysisError(
        code: 'LOCAL_ENGINE_EXITED',
        message: '本地引擎进程已退出：$exitCode',
        retryable: true,
      ),
    );
  }

  void _writeLine(String line) {
    final process = _process;
    if (process == null) {
      throw StateError('Local engine process is not started');
    }
    process.writeLine(line);
  }

  void _ensureConnected() {
    if (!_connected || _process == null || _paths == null) {
      throw StateError('LocalAnalysisClient is not connected');
    }
  }

  static void _complete(Completer<void>? completer) {
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }
}

class _AnalysisAggregator {
  _AnalysisAggregator({required this.fen, required this.multipv})
    : _startedAt = DateTime.now();

  final String fen;
  final int multipv;
  final DateTime _startedAt;
  final _latestLines = <int, ParsedUciInfoLine>{};
  var _maxDepth = 0;
  int? _nodes;
  int? _nps;
  int? _elapsedMs;

  bool get hasLines => _latestLines.isNotEmpty;

  void accept(ParsedUciInfoLine info) {
    if (info.depth case final depth?) {
      _maxDepth = depth > _maxDepth ? depth : _maxDepth;
    }
    if (info.nodes case final nodes?) {
      _nodes = nodes;
    }
    if (info.nps case final nps?) {
      _nps = nps;
    }
    if (info.elapsedMs case final elapsedMs?) {
      _elapsedMs = elapsedMs;
    }
    _latestLines[info.multipv] = info;
  }

  AnalysisUpdate snapshot() {
    final lines = _latestLines.values.toList(growable: false)
      ..sort((left, right) => left.multipv.compareTo(right.multipv));
    return AnalysisUpdate(
      fen: fen,
      maxDepth: _maxDepth,
      elapsedMs:
          _elapsedMs ?? DateTime.now().difference(_startedAt).inMilliseconds,
      nodes: _nodes,
      nps: _nps,
      lines: [for (final line in lines) _toAnalysisLine(line)],
      debug: AnalysisDebugDto(lineCount: lines.length),
    );
  }

  AnalysisLineDto _toAnalysisLine(ParsedUciInfoLine info) {
    return AnalysisLineDto(
      multipv: info.multipv,
      depth: info.depth ?? 0,
      scoreCp: info.scoreCp,
      mate: info.mate,
      pv: info.pv,
      pvCn: pvToChineseMoves(fen, info.pv),
      arrows: _firstMoveArrows(info),
      raw: info.raw,
    );
  }

  List<AnalysisArrowDto> _firstMoveArrows(ParsedUciInfoLine info) {
    final firstMove = info.pv.firstOrNull;
    if (firstMove == null ||
        !RegExp(r'^[a-i][0-9][a-i][0-9]$').hasMatch(firstMove)) {
      return const [];
    }
    return [
      AnalysisArrowDto(
        from: firstMove.substring(0, 2),
        to: firstMove.substring(2, 4),
        rank: info.multipv,
      ),
    ];
  }
}
