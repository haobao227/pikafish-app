enum CloudBookResultKind {
  moves,
  unknown,
  noBestMove,
  invalidBoard,
  checkmate,
  stalemate,
}

class CloudBookQueryResult {
  const CloudBookQueryResult({required this.kind, this.candidates = const []});

  const CloudBookQueryResult.moves(this.candidates)
    : kind = CloudBookResultKind.moves;

  const CloudBookQueryResult.status(this.kind) : candidates = const [];

  final CloudBookResultKind kind;
  final List<OpeningBookCandidate> candidates;
}

class OpeningBookCandidate {
  const OpeningBookCandidate({
    required this.move,
    this.scoreCp,
    this.rawScore,
    this.rank,
    this.winrate,
    this.note,
    this.isEndgameRecommendation = false,
    this.endgameMetric,
  });

  final String move;
  final int? scoreCp;
  final String? rawScore;
  final int? rank;
  final double? winrate;
  final String? note;
  final bool isEndgameRecommendation;
  final String? endgameMetric;

  OpeningBookCandidate copyWith({
    String? move,
    int? scoreCp,
    String? rawScore,
    int? rank,
    double? winrate,
    String? note,
    bool? isEndgameRecommendation,
    String? endgameMetric,
  }) {
    return OpeningBookCandidate(
      move: move ?? this.move,
      scoreCp: scoreCp ?? this.scoreCp,
      rawScore: rawScore ?? this.rawScore,
      rank: rank ?? this.rank,
      winrate: winrate ?? this.winrate,
      note: note ?? this.note,
      isEndgameRecommendation:
          isEndgameRecommendation ?? this.isEndgameRecommendation,
      endgameMetric: endgameMetric ?? this.endgameMetric,
    );
  }
}
