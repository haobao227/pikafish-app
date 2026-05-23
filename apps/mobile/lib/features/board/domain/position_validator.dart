import 'piece.dart';
import 'position_state.dart';
import 'square.dart';

class PositionValidationResult {
  PositionValidationResult(Iterable<String> errors)
    : errors = List<String>.unmodifiable(errors);

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}

class PositionValidator {
  const PositionValidator._();

  static PositionValidationResult validate(PositionState position) {
    final errors = <String>[];
    BoardSquare? redKing;
    BoardSquare? blackKing;
    var redKingCount = 0;
    var blackKingCount = 0;

    for (var rank = 0; rank < BoardSquare.rankCount; rank += 1) {
      for (var file = 0; file < BoardSquare.fileCount; file += 1) {
        final piece = position.pieceAt(file, rank);
        if (piece?.role != PieceRole.king) {
          continue;
        }

        if (piece!.color == PieceColor.red) {
          redKingCount += 1;
          redKing = BoardSquare(file, rank);
        } else {
          blackKingCount += 1;
          blackKing = BoardSquare(file, rank);
        }
      }
    }

    if (redKingCount != 1) {
      errors.add('red_king_count');
    }
    if (blackKingCount != 1) {
      errors.add('black_king_count');
    }
    if (redKingCount == 1 &&
        blackKingCount == 1 &&
        redKing!.file == blackKing!.file &&
        _isFileClearBetween(
          position,
          redKing.file,
          blackKing.rank,
          redKing.rank,
        )) {
      errors.add('facing_kings');
    }

    return PositionValidationResult(errors);
  }

  static bool _isFileClearBetween(
    PositionState position,
    int file,
    int rankA,
    int rankB,
  ) {
    final start = rankA < rankB ? rankA + 1 : rankB + 1;
    final end = rankA < rankB ? rankB : rankA;

    for (var rank = start; rank < end; rank += 1) {
      if (position.pieceAt(file, rank) != null) {
        return false;
      }
    }

    return true;
  }
}
