import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/model_piece_classifier.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/photo_recognition_classifier_factory.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/piece_classifier.dart';

void main() {
  group('PhotoRecognitionClassifierFactory', () {
    test('uses rule classifier when no model runner is provided', () async {
      final classifier = PhotoRecognitionClassifierFactory.build();

      final result = await classifier.classify(
        PhotoPieceClassificationInput(
          detectedPieces: [_detected(displayFile: 4, displayRank: 9)],
          redAtTop: false,
        ),
      );

      expect(result.pieces.single.piece.role, PieceRole.king);
    });

    test('uses model runner when one is provided', () async {
      final classifier = PhotoRecognitionClassifierFactory.build(
        modelRunner: const _FixedRunner(),
      );

      final result = await classifier.classify(
        PhotoPieceClassificationInput(
          detectedPieces: [_detected(displayFile: 0, displayRank: 9)],
          redAtTop: false,
        ),
      );

      expect(result.pieces.single.piece.role, PieceRole.rook);
    });
  });
}

DetectedPhotoPiece _detected({
  required int displayFile,
  required int displayRank,
}) {
  return DetectedPhotoPiece(
    displayFile: displayFile,
    displayRank: displayRank,
    color: PieceColor.red,
    isNearMiss: false,
    glyph: const PhotoGlyphMask([], []),
    patch: PhotoPiecePatch(
      width: 48,
      height: 48,
      rgbBytes: Uint8List(48 * 48 * 3),
    ),
  );
}

class _FixedRunner extends PieceModelRunner {
  const _FixedRunner();

  @override
  Future<PieceModelPrediction> predict(PhotoPiecePatch patch) async {
    return const PieceModelPrediction(label: 'red_rook', confidence: 0.95);
  }
}
