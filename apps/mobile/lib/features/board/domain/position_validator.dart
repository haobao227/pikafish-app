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

  static const _maxCounts = <PieceRole, int>{
    PieceRole.advisor: 2,
    PieceRole.bishop: 2,
    PieceRole.knight: 2,
    PieceRole.rook: 2,
    PieceRole.cannon: 2,
    PieceRole.pawn: 5,
  };

  static final _redAdvisorSquares = <BoardSquare>{
    const BoardSquare(3, 9),
    const BoardSquare(5, 9),
    const BoardSquare(4, 8),
    const BoardSquare(3, 7),
    const BoardSquare(5, 7),
  };

  static final _blackAdvisorSquares = <BoardSquare>{
    const BoardSquare(3, 0),
    const BoardSquare(5, 0),
    const BoardSquare(4, 1),
    const BoardSquare(3, 2),
    const BoardSquare(5, 2),
  };

  static final _redBishopSquares = <BoardSquare>{
    const BoardSquare(2, 9),
    const BoardSquare(6, 9),
    const BoardSquare(0, 7),
    const BoardSquare(4, 7),
    const BoardSquare(8, 7),
    const BoardSquare(2, 5),
    const BoardSquare(6, 5),
  };

  static final _blackBishopSquares = <BoardSquare>{
    const BoardSquare(2, 0),
    const BoardSquare(6, 0),
    const BoardSquare(0, 2),
    const BoardSquare(4, 2),
    const BoardSquare(8, 2),
    const BoardSquare(2, 4),
    const BoardSquare(6, 4),
  };

  static PositionValidationResult validate(PositionState position) {
    final errors = <String>[];
    final counts = <PieceColor, Map<PieceRole, int>>{
      PieceColor.red: {for (final role in PieceRole.values) role: 0},
      PieceColor.black: {for (final role in PieceRole.values) role: 0},
    };
    BoardSquare? redKing;
    BoardSquare? blackKing;

    for (var rank = 0; rank < BoardSquare.rankCount; rank += 1) {
      for (var file = 0; file < BoardSquare.fileCount; file += 1) {
        final piece = position.pieceAt(file, rank);
        if (piece == null) {
          continue;
        }

        final square = BoardSquare(file, rank);
        counts[piece.color]![piece.role] =
            counts[piece.color]![piece.role]! + 1;
        _validatePieceSquare(piece, square, errors);

        if (piece.role == PieceRole.king) {
          if (piece.color == PieceColor.red) {
            redKing = square;
          } else {
            blackKing = square;
          }
        }
      }
    }

    for (final color in PieceColor.values) {
      for (final entry in _maxCounts.entries) {
        final count = counts[color]![entry.key]!;
        if (count > entry.value) {
          _addError(errors, _countErrorCode(color, entry.key));
        }
      }
    }

    final redKingCount = counts[PieceColor.red]![PieceRole.king]!;
    final blackKingCount = counts[PieceColor.black]![PieceRole.king]!;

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

  static String messageFor(String code) {
    return switch (code) {
      'red_king_count' => '红方必须且只能有 1 个帅',
      'black_king_count' => '黑方必须且只能有 1 个将',
      'facing_kings' => '红帅和黑将不能直接照面',
      'red_advisor_count' => '红方仕数量不能超过 2 个',
      'black_advisor_count' => '黑方士数量不能超过 2 个',
      'red_bishop_count' => '红方相数量不能超过 2 个',
      'black_bishop_count' => '黑方象数量不能超过 2 个',
      'red_knight_count' => '红方马数量不能超过 2 个',
      'black_knight_count' => '黑方马数量不能超过 2 个',
      'red_rook_count' => '红方车数量不能超过 2 个',
      'black_rook_count' => '黑方车数量不能超过 2 个',
      'red_cannon_count' => '红方炮数量不能超过 2 个',
      'black_cannon_count' => '黑方炮数量不能超过 2 个',
      'red_pawn_count' => '红方兵数量不能超过 5 个',
      'black_pawn_count' => '黑方卒数量不能超过 5 个',
      'red_king_position' => '红帅必须在九宫内',
      'black_king_position' => '黑将必须在九宫内',
      'red_advisor_position' => '红方仕的位置不合法',
      'black_advisor_position' => '黑方士的位置不合法',
      'red_bishop_position' => '红方相的位置不合法',
      'black_bishop_position' => '黑方象的位置不合法',
      _ => code,
    };
  }

  static void _validatePieceSquare(
    Piece piece,
    BoardSquare square,
    List<String> errors,
  ) {
    switch (piece.role) {
      case PieceRole.king:
        final valid = piece.color == PieceColor.red
            ? _isRedPalace(square)
            : _isBlackPalace(square);
        if (!valid) {
          _addError(
            errors,
            piece.color == PieceColor.red
                ? 'red_king_position'
                : 'black_king_position',
          );
        }
      case PieceRole.advisor:
        final valid = piece.color == PieceColor.red
            ? _redAdvisorSquares.contains(square)
            : _blackAdvisorSquares.contains(square);
        if (!valid) {
          _addError(
            errors,
            piece.color == PieceColor.red
                ? 'red_advisor_position'
                : 'black_advisor_position',
          );
        }
      case PieceRole.bishop:
        final valid = piece.color == PieceColor.red
            ? _redBishopSquares.contains(square)
            : _blackBishopSquares.contains(square);
        if (!valid) {
          _addError(
            errors,
            piece.color == PieceColor.red
                ? 'red_bishop_position'
                : 'black_bishop_position',
          );
        }
      case PieceRole.knight:
      case PieceRole.rook:
      case PieceRole.cannon:
      case PieceRole.pawn:
        break;
    }
  }

  static bool _isRedPalace(BoardSquare square) {
    return square.file >= 3 &&
        square.file <= 5 &&
        square.rank >= 7 &&
        square.rank <= 9;
  }

  static bool _isBlackPalace(BoardSquare square) {
    return square.file >= 3 &&
        square.file <= 5 &&
        square.rank >= 0 &&
        square.rank <= 2;
  }

  static String _countErrorCode(PieceColor color, PieceRole role) {
    final colorPrefix = color == PieceColor.red ? 'red' : 'black';
    return '${colorPrefix}_${role.name}_count';
  }

  static void _addError(List<String> errors, String code) {
    if (!errors.contains(code)) {
      errors.add(code);
    }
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
