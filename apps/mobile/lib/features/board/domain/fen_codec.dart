import 'piece.dart';
import 'position_state.dart';
import 'square.dart';

class FenCodec {
  const FenCodec._();

  static PositionState parse(String fen) {
    final fields = fen.trim().split(RegExp(r'\s+'));
    if (fields.length != 2 && fields.length != 6) {
      throw const FormatException('FEN must contain 2 or 6 fields');
    }

    final ranks = fields[0].split('/');
    if (ranks.length != BoardSquare.rankCount) {
      throw const FormatException('FEN board must contain 10 ranks');
    }

    final board = <List<Piece?>>[];
    for (final rankText in ranks) {
      board.add(_parseRank(rankText));
    }

    return PositionState(board: board, sideToMove: _parseSideToMove(fields[1]));
  }

  static String write(PositionState position) {
    final boardText = position.board.map(_writeRank).join('/');
    final sideText = switch (position.sideToMove) {
      SideToMove.red => 'w',
      SideToMove.black => 'b',
    };
    return '$boardText $sideText';
  }

  static String writeFull(
    PositionState position, {
    int halfmoveClock = 0,
    int fullmoveNumber = 1,
  }) {
    return '${write(position)} - - $halfmoveClock $fullmoveNumber';
  }

  static List<Piece?> _parseRank(String rankText) {
    final rank = <Piece?>[];
    var previousWasDigit = false;

    for (var index = 0; index < rankText.length; index += 1) {
      final char = rankText[index];
      final emptyCount = int.tryParse(char);
      if (emptyCount != null) {
        if (previousWasDigit) {
          throw const FormatException(
            'FEN rank cannot contain consecutive digits',
          );
        }
        if (emptyCount < 1 || emptyCount > BoardSquare.fileCount) {
          throw FormatException('Invalid empty square count: $char');
        }
        rank.addAll(List<Piece?>.filled(emptyCount, null));
        previousWasDigit = true;
      } else {
        final piece = Piece.fromFenSymbol(char);
        if (piece == null) {
          throw FormatException('Invalid FEN piece: $char');
        }
        rank.add(piece);
        previousWasDigit = false;
      }

      if (rank.length > BoardSquare.fileCount) {
        throw const FormatException('FEN rank is wider than 9 files');
      }
    }

    if (rank.length != BoardSquare.fileCount) {
      throw const FormatException('FEN rank must be exactly 9 files');
    }

    return rank;
  }

  static SideToMove _parseSideToMove(String value) {
    return switch (value) {
      'w' => SideToMove.red,
      'b' => SideToMove.black,
      _ => throw FormatException('Invalid side-to-move: $value'),
    };
  }

  static String _writeRank(List<Piece?> rank) {
    if (rank.length != BoardSquare.fileCount) {
      throw ArgumentError.value(rank.length, 'rank.length', 'must be 9');
    }

    final buffer = StringBuffer();
    var emptyCount = 0;

    for (final piece in rank) {
      if (piece == null) {
        emptyCount += 1;
        continue;
      }

      if (emptyCount > 0) {
        buffer.write(emptyCount);
        emptyCount = 0;
      }
      buffer.write(piece.fenSymbol);
    }

    if (emptyCount > 0) {
      buffer.write(emptyCount);
    }

    return buffer.toString();
  }
}
