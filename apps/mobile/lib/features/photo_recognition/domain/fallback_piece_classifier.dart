import '../../board/domain/square.dart';
import 'piece_classifier.dart';

class FallbackPieceClassifier extends PieceClassifier {
  const FallbackPieceClassifier({
    required this.primary,
    required this.fallback,
  });

  final PieceClassifier primary;
  final PieceClassifier fallback;

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    late final PhotoPieceClassification primaryResult;
    try {
      primaryResult = await primary.classify(input);
    } on Object {
      return fallback.classify(input);
    }

    if (primaryResult.unresolvedCount == 0) {
      return primaryResult;
    }

    final fallbackResult = await fallback.classify(input);
    final merged = <BoardSquare, RecognizedPhotoPiece>{
      for (final recognized in fallbackResult.pieces)
        recognized.square: recognized,
      for (final recognized in primaryResult.pieces)
        recognized.square: recognized,
    };

    var unresolvedCount = 0;
    for (final detected in input.detectedPieces) {
      if (detected.isNearMiss) {
        continue;
      }
      final square = detected.logicalSquare(redAtTop: input.redAtTop);
      if (!merged.containsKey(square)) {
        unresolvedCount += 1;
      }
    }

    return PhotoPieceClassification(
      pieces: merged.values.toList(growable: false),
      unresolvedCount: unresolvedCount,
    );
  }
}
