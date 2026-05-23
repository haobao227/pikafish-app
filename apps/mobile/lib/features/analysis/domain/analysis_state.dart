import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';

enum AnalysisConnectionState {
  disconnected,
  connecting,
  ready,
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
    Object? currentFen = _unset,
    Object? depth = _unset,
    Object? elapsedMs = _unset,
    Object? nps = _unset,
    Object? nodes = _unset,
    List<MoveLine>? lines,
    Object? errorText = _unset,
  }) {
    return AnalysisState(
      enabled: enabled ?? this.enabled,
      connection: connection ?? this.connection,
      multipv: multipv ?? this.multipv,
      currentFen: currentFen == _unset
          ? this.currentFen
          : currentFen as String?,
      depth: depth == _unset ? this.depth : depth as int?,
      elapsedMs: elapsedMs == _unset ? this.elapsedMs : elapsedMs as int?,
      nps: nps == _unset ? this.nps : nps as int?,
      nodes: nodes == _unset ? this.nodes : nodes as int?,
      lines: lines ?? this.lines,
      errorText: errorText == _unset ? this.errorText : errorText as String?,
    );
  }
}
