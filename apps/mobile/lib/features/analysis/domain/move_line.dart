import 'package:pikafish_mobile/core/protocol/messages.dart';

class MoveLine {
  MoveLine({
    required this.multipv,
    required this.depth,
    required List<String> pv,
    required List<String> pvCn,
    required List<AnalysisArrow> arrows,
    required this.raw,
    this.scoreCp,
    this.mate,
  }) : pv = List<String>.unmodifiable(pv),
       pvCn = List<String>.unmodifiable(pvCn),
       arrows = List<AnalysisArrow>.unmodifiable(arrows);

  factory MoveLine.fromDto(AnalysisLineDto dto) {
    return MoveLine(
      multipv: dto.multipv,
      depth: dto.depth,
      scoreCp: dto.scoreCp,
      mate: dto.mate,
      pv: dto.pv,
      pvCn: dto.pvCn,
      arrows: dto.arrows.map(AnalysisArrow.fromDto).toList(growable: false),
      raw: dto.raw,
    );
  }

  final int multipv;
  final int depth;
  final int? scoreCp;
  final int? mate;
  final List<String> pv;
  final List<String> pvCn;
  final List<AnalysisArrow> arrows;
  final String raw;
}

class AnalysisArrow {
  const AnalysisArrow({
    required this.from,
    required this.to,
    required this.rank,
    this.color,
  });

  factory AnalysisArrow.fromDto(AnalysisArrowDto dto) {
    return AnalysisArrow(
      from: dto.from,
      to: dto.to,
      rank: dto.rank,
      color: dto.color,
    );
  }

  final String from;
  final String to;
  final int rank;
  final String? color;
}
