import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/model_piece_classifier.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/piece_classifier.dart';

void main() {
  group('ModelPieceClassifier', () {
    test('accepts predictions above the confidence threshold', () async {
      final runner = _FakePieceModelRunner([
        const PieceModelPrediction(label: 'red_rook', confidence: 0.91),
      ]);
      final classifier = ModelPieceClassifier(runner: runner);

      final result = await classifier.classify(
        PhotoPieceClassificationInput(
          detectedPieces: [_detected(displayFile: 0, displayRank: 9)],
          redAtTop: false,
        ),
      );

      expect(result.unresolvedCount, 0);
      expect(result.pieces.single.square, const BoardSquare(0, 9));
      expect(
        result.pieces.single.piece,
        const Piece(PieceColor.red, PieceRole.rook),
      );
      expect(runner.seenPatchCount, 1);
    });

    test('marks low confidence predictions as unresolved', () async {
      final runner = _FakePieceModelRunner([
        const PieceModelPrediction(label: 'red_rook', confidence: 0.64),
      ]);
      final classifier = ModelPieceClassifier(runner: runner);

      final result = await classifier.classify(
        PhotoPieceClassificationInput(
          detectedPieces: [_detected(displayFile: 0, displayRank: 9)],
          redAtTop: false,
        ),
      );

      expect(result.pieces, isEmpty);
      expect(result.unresolvedCount, 1);
    });

    test('ignores unknown labels', () async {
      final runner = _FakePieceModelRunner([
        const PieceModelPrediction(label: 'red_elephant', confidence: 0.99),
      ]);
      final classifier = ModelPieceClassifier(runner: runner);

      final result = await classifier.classify(
        PhotoPieceClassificationInput(
          detectedPieces: [_detected(displayFile: 0, displayRank: 9)],
          redAtTop: false,
        ),
      );

      expect(result.pieces, isEmpty);
      expect(result.unresolvedCount, 1);
    });
  });
}

DetectedPhotoPiece _detected({
  required int displayFile,
  required int displayRank,
  bool isNearMiss = false,
}) {
  return DetectedPhotoPiece(
    displayFile: displayFile,
    displayRank: displayRank,
    color: PieceColor.red,
    isNearMiss: isNearMiss,
    glyph: const PhotoGlyphMask([], []),
    patch: PhotoPiecePatch(
      width: 48,
      height: 48,
      rgbBytes: Uint8List(48 * 48 * 3),
    ),
  );
}

class _FakePieceModelRunner extends PieceModelRunner {
  _FakePieceModelRunner(this.predictions);

  final List<PieceModelPrediction> predictions;
  var seenPatchCount = 0;

  @override
  Future<PieceModelPrediction> predict(PhotoPiecePatch patch) async {
    return predictions[seenPatchCount++];
  }
}
