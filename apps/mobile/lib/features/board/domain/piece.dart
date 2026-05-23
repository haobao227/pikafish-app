enum PieceColor { red, black }

enum PieceRole { king, advisor, bishop, knight, rook, cannon, pawn }

class Piece {
  const Piece(this.color, this.role);

  final PieceColor color;
  final PieceRole role;

  String get code {
    final colorPrefix = switch (color) {
      PieceColor.red => 'r',
      PieceColor.black => 'b',
    };
    return '$colorPrefix${role.fenSymbol}';
  }

  String get fenSymbol {
    final symbol = role.fenSymbol;
    return color == PieceColor.red ? symbol.toUpperCase() : symbol;
  }

  static Piece? fromFenSymbol(String symbol) {
    if (symbol.length != 1) {
      return null;
    }

    final lowerSymbol = symbol.toLowerCase();
    final role = PieceRoleX.fromFenSymbol(lowerSymbol);
    if (role == null) {
      return null;
    }

    final color = symbol == lowerSymbol ? PieceColor.black : PieceColor.red;
    return Piece(color, role);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Piece && color == other.color && role == other.role;
  }

  @override
  int get hashCode => Object.hash(color, role);

  @override
  String toString() => 'Piece($color, $role)';
}

extension PieceRoleX on PieceRole {
  String get fenSymbol {
    return switch (this) {
      PieceRole.king => 'k',
      PieceRole.advisor => 'a',
      PieceRole.bishop => 'b',
      PieceRole.knight => 'n',
      PieceRole.rook => 'r',
      PieceRole.cannon => 'c',
      PieceRole.pawn => 'p',
    };
  }

  static PieceRole? fromFenSymbol(String symbol) {
    return switch (symbol) {
      'k' => PieceRole.king,
      'a' => PieceRole.advisor,
      'b' => PieceRole.bishop,
      'n' => PieceRole.knight,
      'r' => PieceRole.rook,
      'c' => PieceRole.cannon,
      'p' => PieceRole.pawn,
      _ => null,
    };
  }
}
