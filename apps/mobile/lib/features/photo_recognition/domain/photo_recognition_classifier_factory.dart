import 'fallback_piece_classifier.dart';
import 'model_piece_classifier.dart';
import 'piece_classifier.dart';
import 'rule_based_piece_classifier.dart';

class PhotoRecognitionClassifierFactory {
  const PhotoRecognitionClassifierFactory._();

  static PieceClassifier build({PieceModelRunner? modelRunner}) {
    const ruleClassifier = RuleBasedPieceClassifier();
    if (modelRunner == null) {
      return ruleClassifier;
    }
    return FallbackPieceClassifier(
      primary: ModelPieceClassifier(runner: modelRunner),
      fallback: ruleClassifier,
    );
  }
}
