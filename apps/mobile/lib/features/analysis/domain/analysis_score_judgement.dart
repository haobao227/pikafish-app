import 'analysis_score.dart';

class AnalysisScoreJudgementConfig {
  const AnalysisScoreJudgementConfig({
    required this.balancedMaxAbs,
    required this.slightMaxAbs,
    required this.bigMaxAbs,
  }) : assert(balancedMaxAbs >= 0),
       assert(slightMaxAbs > balancedMaxAbs),
       assert(bigMaxAbs > slightMaxAbs);

  final int balancedMaxAbs;
  final int slightMaxAbs;
  final int bigMaxAbs;
}

const defaultAnalysisScoreJudgementConfig = AnalysisScoreJudgementConfig(
  balancedMaxAbs: 60,
  slightMaxAbs: 200,
  bigMaxAbs: 400,
);

String? analysisScoreJudgementLabel({
  int? scoreCp,
  int? mate,
  AnalysisScorePerspective perspective = AnalysisScorePerspective.red,
  AnalysisScoreJudgementConfig config = defaultAnalysisScoreJudgementConfig,
}) {
  final displayScoreCp = analysisDisplayScoreCp(
    scoreCp: scoreCp,
    mate: mate,
    perspective: perspective,
  );
  if (displayScoreCp == null) {
    return null;
  }
  if (displayScoreCp.abs() <= config.balancedMaxAbs) {
    return '均势';
  }
  if (displayScoreCp > 0) {
    if (displayScoreCp <= config.slightMaxAbs) {
      return '略优';
    }
    if (displayScoreCp <= config.bigMaxAbs) {
      return '大优';
    }
    return '胜势';
  }
  if (displayScoreCp >= -config.slightMaxAbs) {
    return '稍劣';
  }
  if (displayScoreCp >= -config.bigMaxAbs) {
    return '大劣';
  }
  return '败势';
}
