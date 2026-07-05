const analysisMateWinScoreCp = 31999;

enum AnalysisScorePerspective { red, black }

int scoreCpForMate(int mate) {
  return mate >= 0 ? analysisMateWinScoreCp : -analysisMateWinScoreCp;
}

int? analysisDisplayScoreCp({
  int? scoreCp,
  int? mate,
  AnalysisScorePerspective perspective = AnalysisScorePerspective.red,
}) {
  final rawScoreCp = mate != null ? scoreCpForMate(mate) : scoreCp;
  if (rawScoreCp == null) {
    return null;
  }
  return switch (perspective) {
    AnalysisScorePerspective.red => rawScoreCp,
    AnalysisScorePerspective.black => -rawScoreCp,
  };
}

AnalysisScorePerspective scorePerspectiveForBoardFlipped(bool boardFlipped) {
  return boardFlipped
      ? AnalysisScorePerspective.black
      : AnalysisScorePerspective.red;
}

int? redPerspectiveScoreCp({int? scoreCp, int? mate}) {
  if (mate != null) {
    return scoreCpForMate(mate);
  }
  return scoreCp;
}
