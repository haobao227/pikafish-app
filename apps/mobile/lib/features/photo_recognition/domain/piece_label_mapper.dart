import '../../board/domain/piece.dart';

class PieceLabelMapper {
  const PieceLabelMapper();

  static const labels = [
    'red_king',
    'red_advisor',
    'red_bishop',
    'red_knight',
    'red_rook',
    'red_cannon',
    'red_pawn',
    'black_king',
    'black_advisor',
    'black_bishop',
    'black_knight',
    'black_rook',
    'black_cannon',
    'black_pawn',
  ];

  Piece? pieceForLabel(String label) {
    switch (label) {
      case 'red_king':
        return const Piece(PieceColor.red, PieceRole.king);
      case 'red_advisor':
        return const Piece(PieceColor.red, PieceRole.advisor);
      case 'red_bishop':
        return const Piece(PieceColor.red, PieceRole.bishop);
      case 'red_knight':
        return const Piece(PieceColor.red, PieceRole.knight);
      case 'red_rook':
        return const Piece(PieceColor.red, PieceRole.rook);
      case 'red_cannon':
        return const Piece(PieceColor.red, PieceRole.cannon);
      case 'red_pawn':
        return const Piece(PieceColor.red, PieceRole.pawn);
      case 'black_king':
        return const Piece(PieceColor.black, PieceRole.king);
      case 'black_advisor':
        return const Piece(PieceColor.black, PieceRole.advisor);
      case 'black_bishop':
        return const Piece(PieceColor.black, PieceRole.bishop);
      case 'black_knight':
        return const Piece(PieceColor.black, PieceRole.knight);
      case 'black_rook':
        return const Piece(PieceColor.black, PieceRole.rook);
      case 'black_cannon':
        return const Piece(PieceColor.black, PieceRole.cannon);
      case 'black_pawn':
        return const Piece(PieceColor.black, PieceRole.pawn);
    }
    return null;
  }
}
