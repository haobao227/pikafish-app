import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';

enum AnalysisConnectionState {
  disconnected,
  connecting,
  ready,
  analyzing,
  error,
}

class AnalysisState {
  AnalysisState({
    required this.enabled,
    required this.connection,
    required this.multipv,
    required List<MoveLine> lines,
    this.currentFen,
    this.depth,
    this.elapsedMs,
    this.nps,
    this.nodes,
    this.errorText,
  }) : lines = List<MoveLine>.unmodifiable(lines);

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
  final List<MoveLine> lines;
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
    List<MoveLine>? lines,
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
      lines: lines ?? this.lines,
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
      lines: lines,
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
      lines: lines,
      errorText: null,
    );
  }
}
