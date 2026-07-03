import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/fallback_piece_classifier.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/piece_classifier.dart';

void main() {
  group('FallbackPieceClassifier', () {
    test('returns fallback result when primary throws', () async {
      final classifier = const FallbackPieceClassifier(
        primary: _ThrowingClassifier(),
        fallback: _FixedClassifier(
          PhotoPieceClassification(
            pieces: [
              RecognizedPhotoPiece(
                square: BoardSquare(4, 9),
                piece: Piece(PieceColor.red, PieceRole.king),
              ),
            ],
            unresolvedCount: 0,
          ),
        ),
      );

      final result = await classifier.classify(
        PhotoPieceClassificationInput(
          detectedPieces: [_detected(4, 9)],
          redAtTop: false,
        ),
      );

      expect(result.unresolvedCount, 0);
      expect(result.pieces.single.piece.role, PieceRole.king);
    });

    test(
      'keeps primary result and uses fallback for missing squares',
      () async {
        final classifier = const FallbackPieceClassifier(
          primary: _FixedClassifier(
            PhotoPieceClassification(
              pieces: [
                RecognizedPhotoPiece(
                  square: BoardSquare(0, 9),
                  piece: Piece(PieceColor.red, PieceRole.rook),
                ),
              ],
              unresolvedCount: 1,
            ),
          ),
          fallback: _FixedClassifier(
            PhotoPieceClassification(
              pieces: [
                RecognizedPhotoPiece(
                  square: BoardSquare(0, 9),
                  piece: Piece(PieceColor.red, PieceRole.knight),
                ),
                RecognizedPhotoPiece(
                  square: BoardSquare(4, 9),
                  piece: Piece(PieceColor.red, PieceRole.king),
                ),
              ],
              unresolvedCount: 0,
            ),
          ),
        );

        final result = await classifier.classify(
          PhotoPieceClassificationInput(
            detectedPieces: [_detected(0, 9), _detected(4, 9)],
            redAtTop: false,
          ),
        );

        final bySquare = {
          for (final recognized in result.pieces)
            recognized.square: recognized.piece,
        };
        expect(bySquare[const BoardSquare(0, 9)]!.role, PieceRole.rook);
        expect(bySquare[const BoardSquare(4, 9)]!.role, PieceRole.king);
        expect(result.unresolvedCount, 0);
      },
    );

    test(
      'does not count near-miss unrecognized squares as unresolved',
      () async {
        final classifier = const FallbackPieceClassifier(
          primary: _FixedClassifier(
            PhotoPieceClassification(pieces: [], unresolvedCount: 0),
          ),
          fallback: _FixedClassifier(
            PhotoPieceClassification(pieces: [], unresolvedCount: 0),
          ),
        );

        final result = await classifier.classify(
          PhotoPieceClassificationInput(
            detectedPieces: [_detected(3, 4, isNearMiss: true)],
            redAtTop: false,
          ),
        );

        expect(result.pieces, isEmpty);
        expect(result.unresolvedCount, 0);
      },
    );
  });
}

DetectedPhotoPiece _detected(
  int displayFile,
  int displayRank, {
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

class _FixedClassifier extends PieceClassifier {
  const _FixedClassifier(this.result);

  final PhotoPieceClassification result;

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    return result;
  }
}

class _ThrowingClassifier extends PieceClassifier {
  const _ThrowingClassifier();

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    throw StateError('model failed');
  }
}
