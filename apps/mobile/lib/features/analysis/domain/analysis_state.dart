import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';

enum AnalysisConnectionState {
  disconnected,
  connecting,
  ready,
  queued,
  analyzing,
  error,
}

const _unset = Object();

class AnalysisState {
  AnalysisState({
    required this.enabled,
    required this.connection,
    required this.multipv,
    required List<MoveLine> lines,
    List<ScoreHistoryPoint> scoreHistory = const [],
    this.currentFen,
    this.depth,
    this.elapsedMs,
    this.nps,
    this.nodes,
    this.queuePosition,
    this.queueMax,
    this.errorText,
  }) : lines = List<MoveLine>.unmodifiable(lines),
       scoreHistory = List<ScoreHistoryPoint>.unmodifiable(scoreHistory);

  factory AnalysisState.initial() {
    return AnalysisState(
      enabled: false,
      connection: AnalysisConnectionState.disconnected,
      multipv: 3,
      lines: const [],
    );
  }

  final bool enabled;
  final AnalysisConnectionState connection;
  final int multipv;
  final String? currentFen;
  final int? depth;
  final int? elapsedMs;
  final int? nps;
  final int? nodes;
  final int? queuePosition;
  final int? queueMax;
  final List<MoveLine> lines;
  final List<ScoreHistoryPoint> scoreHistory;
  final String? errorText;

  AnalysisState copyWith({
    bool? enabled,
    AnalysisConnectionState? connection,
    int? multipv,
    String? currentFen,
    int? depth,
    int? elapsedMs,
    int? nps,
    int? nodes,
    Object? queuePosition = _unset,
    Object? queueMax = _unset,
    List<MoveLine>? lines,
    List<ScoreHistoryPoint>? scoreHistory,
    String? errorText,
  }) {
    return AnalysisState(
      enabled: enabled ?? this.enabled,
      connection: connection ?? this.connection,
      multipv: multipv ?? this.multipv,
      currentFen: currentFen ?? this.currentFen,
      depth: depth ?? this.depth,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      nps: nps ?? this.nps,
      nodes: nodes ?? this.nodes,
      queuePosition: identical(queuePosition, _unset)
          ? this.queuePosition
          : queuePosition as int?,
      queueMax: identical(queueMax, _unset) ? this.queueMax : queueMax as int?,
      lines: lines ?? this.lines,
      scoreHistory: scoreHistory ?? this.scoreHistory,
      errorText: errorText ?? this.errorText,
    );
  }

  AnalysisState copyWithAnalysisData({
    bool? enabled,
    AnalysisConnectionState? connection,
    String? currentFen,
    int? depth,
    int? elapsedMs,
    int? nps,
    int? nodes,
    required List<MoveLine> lines,
    List<ScoreHistoryPoint> scoreHistory = const [],
    String? errorText,
  }) {
    return AnalysisState(
      enabled: enabled ?? this.enabled,
      connection: connection ?? this.connection,
      multipv: multipv,
      currentFen: currentFen,
      depth: depth,
      elapsedMs: elapsedMs,
      nps: nps,
      nodes: nodes,
      queuePosition: null,
      queueMax: null,
      lines: lines,
      scoreHistory: scoreHistory,
      errorText: errorText,
    );
  }

  AnalysisState clearAnalysisData({
    bool? enabled,
    AnalysisConnectionState? connection,
  }) {
    return copyWithAnalysisData(
      enabled: enabled,
      connection: connection,
      currentFen: null,
      depth: null,
      elapsedMs: null,
      nps: null,
      nodes: null,
      lines: const [],
      scoreHistory: const [],
      errorText: null,
    );
  }

  AnalysisState clearErrorText() {
    return AnalysisState(
      enabled: enabled,
      connection: connection,
      multipv: multipv,
      currentFen: currentFen,
      depth: depth,
      elapsedMs: elapsedMs,
      nps: nps,
      nodes: nodes,
      queuePosition: queuePosition,
      queueMax: queueMax,
      lines: lines,
      scoreHistory: scoreHistory,
      errorText: null,
    );
  }
}

class ScoreHistoryPoint {
  const ScoreHistoryPoint({
    required this.depth,
    required this.elapsedMs,
    required this.scoreCp,
    this.mate,
  });

  final int depth;
  final int elapsedMs;
  final int scoreCp;
  final int? mate;
}
