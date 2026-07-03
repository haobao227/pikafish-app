import 'piece_classifier.dart';
import 'piece_label_mapper.dart';

class PieceModelPrediction {
  const PieceModelPrediction({required this.label, required this.confidence});

  final String label;
  final double confidence;
}

abstract class PieceModelRunner {
  const PieceModelRunner();

  Future<PieceModelPrediction> predict(PhotoPiecePatch patch);
}

class ModelPieceClassifier extends PieceClassifier {
  const ModelPieceClassifier({
    required this.runner,
    this.mapper = const PieceLabelMapper(),
    this.minConfidence = 0.65,
  });

  final PieceModelRunner runner;
  final PieceLabelMapper mapper;
  final double minConfidence;

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    final pieces = <RecognizedPhotoPiece>[];
    var unresolvedCount = 0;

    for (final detected in input.detectedPieces) {
      final prediction = await runner.predict(detected.patch);
      final piece = mapper.pieceForLabel(prediction.label);
      if (piece == null || prediction.confidence < minConfidence) {
        if (!detected.isNearMiss) {
          unresolvedCount += 1;
        }
        continue;
      }
      pieces.add(
        RecognizedPhotoPiece(
          square: detected.logicalSquare(redAtTop: input.redAtTop),
          piece: piece,
        ),
      );
    }

    return PhotoPieceClassification(
      pieces: pieces,
      unresolvedCount: unresolvedCount,
    );
  }
}
