import 'dart:typed_data';

import '../../board/domain/piece.dart';
import '../../board/domain/square.dart';

abstract class PieceClassifier {
  const PieceClassifier();

  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  );
}

class PhotoPieceClassificationInput {
  const PhotoPieceClassificationInput({
    required this.detectedPieces,
    required this.redAtTop,
  });

  final List<DetectedPhotoPiece> detectedPieces;
  final bool redAtTop;
}

class PhotoPieceClassification {
  const PhotoPieceClassification({
    required this.pieces,
    required this.unresolvedCount,
  });

  final List<RecognizedPhotoPiece> pieces;
  final int unresolvedCount;
}

class RecognizedPhotoPiece {
  const RecognizedPhotoPiece({required this.square, required this.piece});

  final BoardSquare square;
  final Piece piece;
}

class DetectedPhotoPiece {
  const DetectedPhotoPiece({
    required this.displayFile,
    required this.displayRank,
    required this.color,
    required this.isNearMiss,
    required this.glyph,
    required this.patch,
  });

  final int displayFile;
  final int displayRank;
  final PieceColor color;
  final bool isNearMiss;
  final PhotoGlyphMask glyph;
  final PhotoPiecePatch patch;

  BoardSquare logicalSquare({required bool redAtTop}) {
    if (!redAtTop) {
      return BoardSquare(displayFile, displayRank);
    }
    return BoardSquare(
      BoardSquare.fileCount - 1 - displayFile,
      BoardSquare.rankCount - 1 - displayRank,
    );
  }
}

class PhotoPiecePatch {
  const PhotoPiecePatch({
    required this.width,
    required this.height,
    required this.rgbBytes,
  });

  static const inputSize = 48;

  final int width;
  final int height;
  final Uint8List rgbBytes;

  List<List<List<List<double>>>> toModelInput() {
    final rows = <List<List<double>>>[];
    var byteIndex = 0;
    for (var y = 0; y < height; y += 1) {
      final row = <List<double>>[];
      for (var x = 0; x < width; x += 1) {
        row.add([
          rgbBytes[byteIndex] / 255.0,
          rgbBytes[byteIndex + 1] / 255.0,
          rgbBytes[byteIndex + 2] / 255.0,
        ]);
        byteIndex += 3;
      }
      rows.add(row);
    }
    return [rows];
  }
}

class PhotoGlyphMask {
  const PhotoGlyphMask(this.bits, this.normalizedBits);

  final List<bool> bits;
  final List<bool> normalizedBits;

  double similarity(PhotoGlyphMask other) {
    final rawSimilarity = _jaccard(bits, other.bits);
    final normalizedSimilarity = _jaccard(normalizedBits, other.normalizedBits);
    return rawSimilarity > normalizedSimilarity
        ? rawSimilarity
        : normalizedSimilarity;
  }

  double _jaccard(List<bool> aBits, List<bool> bBits) {
    var intersection = 0;
    var union = 0;
    for (var index = 0; index < aBits.length; index += 1) {
      final a = aBits[index];
      final b = bBits[index];
      if (a || b) {
        union += 1;
        if (a && b) {
          intersection += 1;
        }
      }
    }
    if (union == 0) {
      return 0;
    }
    return intersection / union;
  }
}
