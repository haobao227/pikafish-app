import '../../board/domain/piece.dart';
import 'piece_classifier.dart';

class RuleBasedPieceClassifier extends PieceClassifier {
  const RuleBasedPieceClassifier();

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    final templates = <_TemplateKey, List<PhotoGlyphMask>>{};
    final unresolved = <DetectedPhotoPiece>[];
    final pieces = <RecognizedPhotoPiece>[];

    for (final detected in input.detectedPieces) {
      final square = detected.logicalSquare(redAtTop: input.redAtTop);
      final role = _startingRoleFor(detected.color, square.file, square.rank);
      if (role == null) {
        unresolved.add(detected);
        continue;
      }
      pieces.add(
        RecognizedPhotoPiece(
          square: square,
          piece: Piece(detected.color, role),
        ),
      );
      templates
          .putIfAbsent(_TemplateKey(detected.color, role), () => [])
          .add(detected.glyph);
    }

    var unresolvedCount = 0;
    for (final detected in unresolved) {
      final role = _classifyByTemplate(detected, templates);
      if (role == null) {
        if (!detected.isNearMiss) {
          unresolvedCount += 1;
        }
        continue;
      }
      pieces.add(
        RecognizedPhotoPiece(
          square: detected.logicalSquare(redAtTop: input.redAtTop),
          piece: Piece(detected.color, role),
        ),
      );
    }

    return PhotoPieceClassification(
      pieces: pieces,
      unresolvedCount: unresolvedCount,
    );
  }

  PieceRole? _classifyByTemplate(
    DetectedPhotoPiece piece,
    Map<_TemplateKey, List<PhotoGlyphMask>> templates,
  ) {
    PieceRole? bestRole;
    var bestScore = 0.0;
    var secondBestScore = 0.0;
    for (final entry in templates.entries) {
      if (entry.key.color != piece.color) {
        continue;
      }
      for (final template in entry.value) {
        final score = piece.glyph.similarity(template);
        if (score > bestScore) {
          secondBestScore = bestScore;
          bestScore = score;
          bestRole = entry.key.role;
        } else if (score > secondBestScore) {
          secondBestScore = score;
        }
      }
    }
    if (bestScore >= 0.5) {
      return bestRole;
    }

    final hasClearMatch =
        bestScore >= 0.32 && bestScore - secondBestScore >= 0.06;
    return hasClearMatch ? bestRole : null;
  }
}

PieceRole? _startingRoleFor(PieceColor color, int file, int rank) {
  const backRank = [
    PieceRole.rook,
    PieceRole.knight,
    PieceRole.bishop,
    PieceRole.advisor,
    PieceRole.king,
    PieceRole.advisor,
    PieceRole.bishop,
    PieceRole.knight,
    PieceRole.rook,
  ];
  if (color == PieceColor.black) {
    if (rank == 0) {
      return backRank[file];
    }
    if (rank == 2 && (file == 1 || file == 7)) {
      return PieceRole.cannon;
    }
    if (rank == 3 && file.isEven) {
      return PieceRole.pawn;
    }
  } else {
    if (rank == 9) {
      return backRank[file];
    }
    if (rank == 7 && (file == 1 || file == 7)) {
      return PieceRole.cannon;
    }
    if (rank == 6 && file.isEven) {
      return PieceRole.pawn;
    }
  }
  return null;
}

class _TemplateKey {
  const _TemplateKey(this.color, this.role);

  final PieceColor color;
  final PieceRole role;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _TemplateKey && color == other.color && role == other.role;
  }

  @override
  int get hashCode => Object.hash(color, role);
}
