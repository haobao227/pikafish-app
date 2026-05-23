import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';

void main() {
  group('FenCodec', () {
    const startingFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    test('parses and writes the Xiangqi starting position', () {
      final position = FenCodec.parse(startingFen);

      expect(position.sideToMove, SideToMove.red);
      expect(position.mode, BoardMode.play);
      expect(position.pieceAt(0, 0)?.code, 'br');
      expect(position.pieceAt(4, 9)?.code, 'rk');
      expect(
        position.pieceAt(0, 0),
        const Piece(PieceColor.black, PieceRole.rook),
      );
      expect(
        position.pieceAt(4, 0),
        const Piece(PieceColor.black, PieceRole.king),
      );
      expect(
        position.pieceAt(1, 2),
        const Piece(PieceColor.black, PieceRole.cannon),
      );
      expect(
        position.pieceAt(0, 6),
        const Piece(PieceColor.red, PieceRole.pawn),
      );
      expect(
        position.pieceAt(7, 7),
        const Piece(PieceColor.red, PieceRole.cannon),
      );
      expect(
        position.pieceAt(4, 9),
        const Piece(PieceColor.red, PieceRole.king),
      );
      expect(position.pieceAt(4, 4), isNull);

      expect(FenCodec.write(position), startingFen);
    });

    test('parses black side to move', () {
      final position = FenCodec.parse('9/9/9/9/9/9/9/9/9/9 b');

      expect(position.sideToMove, SideToMove.black);
      expect(FenCodec.write(position), '9/9/9/9/9/9/9/9/9/9 b');
    });

    test('rejects FEN with invalid rank count', () {
      expect(
        () => FenCodec.parse('9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
      expect(
        () => FenCodec.parse('9/9/9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
    });

    test('rejects FEN ranks whose width is not nine files', () {
      expect(
        () => FenCodec.parse('8/9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
      expect(
        () => FenCodec.parse('10/9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
    });

    test('rejects unknown pieces and side-to-move values', () {
      expect(
        () => FenCodec.parse('8x/9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
      expect(
        () => FenCodec.parse('9/9/9/9/9/9/9/9/9/9 r'),
        throwsFormatException,
      );
    });

    test('rejects malformed FEN field count', () {
      expect(
        () => FenCodec.parse('9/9/9/9/9/9/9/9/9/9'),
        throwsFormatException,
      );
      expect(
        () => FenCodec.parse('9/9/9/9/9/9/9/9/9/9 w extra'),
        throwsFormatException,
      );
    });
  });
}
