import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';
import 'package:pikafish_mobile/features/board/domain/position_text_parser.dart';

void main() {
  group('PositionTextParser', () {
    const fen = '4k4/9/9/9/4p4/9/9/9/9/4K4 b';

    test('parses bare Xiangqi FEN', () {
      final position = PositionTextParser.parse(fen);

      expect(position.sideToMove, SideToMove.black);
      expect(
        position.pieceAt(4, 0),
        const Piece(PieceColor.black, PieceRole.king),
      );
      expect(
        position.pieceAt(4, 9),
        const Piece(PieceColor.red, PieceRole.king),
      );
    });

    test('parses labelled FEN text with Chinese punctuation', () {
      final position = PositionTextParser.parse('FEN：$fen');

      expect(position.sideToMove, SideToMove.black);
      expect(
        position.pieceAt(4, 4),
        const Piece(PieceColor.black, PieceRole.pawn),
      );
    });

    test('parses UCI position fen text and ignores trailing move text', () {
      final position = PositionTextParser.parse('position fen $fen moves e9e8');

      expect(position.sideToMove, SideToMove.black);
      expect(
        position.pieceAt(4, 4),
        const Piece(PieceColor.black, PieceRole.pawn),
      );
    });

    test('rejects empty and malformed position text', () {
      expect(() => PositionTextParser.parse(''), throwsFormatException);
      expect(
        () => PositionTextParser.parse('not a xiangqi position'),
        throwsFormatException,
      );
    });
  });
}
