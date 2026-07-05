import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_score_judgement.dart';

void main() {
  group('analysisScoreJudgementLabel', () {
    test('uses configured score bands around balanced positions', () {
      expect(analysisScoreJudgementLabel(scoreCp: -60), '均势');
      expect(analysisScoreJudgementLabel(scoreCp: 0), '均势');
      expect(analysisScoreJudgementLabel(scoreCp: 60), '均势');
      expect(analysisScoreJudgementLabel(scoreCp: 61), '略优');
      expect(analysisScoreJudgementLabel(scoreCp: 200), '略优');
      expect(analysisScoreJudgementLabel(scoreCp: 201), '大优');
      expect(analysisScoreJudgementLabel(scoreCp: 400), '大优');
      expect(analysisScoreJudgementLabel(scoreCp: 401), '胜势');
      expect(analysisScoreJudgementLabel(scoreCp: -61), '稍劣');
      expect(analysisScoreJudgementLabel(scoreCp: -200), '稍劣');
      expect(analysisScoreJudgementLabel(scoreCp: -201), '大劣');
      expect(analysisScoreJudgementLabel(scoreCp: -400), '大劣');
      expect(analysisScoreJudgementLabel(scoreCp: -401), '败势');
    });

    test('can tune thresholds from code configuration', () {
      const config = AnalysisScoreJudgementConfig(
        balancedMaxAbs: 30,
        slightMaxAbs: 100,
        bigMaxAbs: 250,
      );

      expect(analysisScoreJudgementLabel(scoreCp: 31, config: config), '略优');
      expect(analysisScoreJudgementLabel(scoreCp: 101, config: config), '大优');
      expect(analysisScoreJudgementLabel(scoreCp: 251, config: config), '胜势');
      expect(analysisScoreJudgementLabel(scoreCp: -251, config: config), '败势');
    });

    test('maps mate scores directly to terminal advantage labels', () {
      expect(analysisScoreJudgementLabel(mate: 1), '胜势');
      expect(analysisScoreJudgementLabel(mate: -1), '败势');
      expect(analysisScoreJudgementLabel(), isNull);
    });
  });
}
