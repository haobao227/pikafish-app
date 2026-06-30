const analysisMateWinScoreCp = 31999;

int scoreCpForMate(int mate) {
  return mate >= 0 ? analysisMateWinScoreCp : -analysisMateWinScoreCp;
}

int? analysisDisplayScoreCp({int? scoreCp, int? mate}) {
  if (mate != null) {
    return scoreCpForMate(mate);
  }
  return scoreCp;
}
