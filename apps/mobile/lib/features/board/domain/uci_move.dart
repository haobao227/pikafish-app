import 'square.dart';

class UciMove {
  const UciMove({required this.from, required this.to});

  final BoardSquare from;
  final BoardSquare to;

  static UciMove parse(String value) {
    if (value.length != 4) {
      throw const FormatException('UCI move must be exactly 4 characters');
    }

    return UciMove(
      from: _parseSquare(value.substring(0, 2)),
      to: _parseSquare(value.substring(2, 4)),
    );
  }

  static BoardSquare _parseSquare(String value) {
    final fileCode = value.codeUnitAt(0);
    final rankCode = value.codeUnitAt(1);

    if (fileCode < 97 || fileCode > 105 || rankCode < 48 || rankCode > 57) {
      throw FormatException('Invalid UCI square: $value');
    }

    final square = BoardSquare(
      fileCode - 97,
      BoardSquare.rankCount - 1 - (rankCode - 48),
    );
    if (!square.isInsideBoard) {
      throw FormatException('UCI square is outside the board: $value');
    }

    return square;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is UciMove && from == other.from && to == other.to;
  }

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => '${_writeSquare(from)}${_writeSquare(to)}';

  static String _writeSquare(BoardSquare square) {
    if (!square.isInsideBoard) {
      throw ArgumentError.value(square, 'square', 'must be inside the board');
    }

    return '${String.fromCharCode(97 + square.file)}${BoardSquare.rankCount - 1 - square.rank}';
  }
}
