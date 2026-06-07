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

    test('parses full six-field FEN while preserving board and side', () {
      final position = FenCodec.parse(
        'rnbakabr1/9/1c4nc1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C1N2/9/RNBAKAB1R w - - 4 3',
      );

      expect(position.sideToMove, SideToMove.red);
      expect(position.pieceAt(0, 0)?.code, 'br');
      expect(position.pieceAt(6, 2)?.code, 'bn');
      expect(FenCodec.write(position), contains(' w'));
    });

    test('writes full clipboard FEN with default counters', () {
      final position = FenCodec.parse(startingFen);

      expect(FenCodec.writeFull(position), '$startingFen - - 0 1');
    });

    test('defensively copies and exposes an immutable board view', () {
      final sourceBoard = List.generate(
        10,
        (_) => List<Piece?>.filled(9, null, growable: true),
        growable: true,
      );
      sourceBoard[0][0] = const Piece(PieceColor.black, PieceRole.rook);

      final position = PositionState(
        board: sourceBoard,
        sideToMove: SideToMove.red,
      );

      sourceBoard[0][0] = const Piece(PieceColor.red, PieceRole.king);
      sourceBoard[0].clear();

      expect(position.pieceAt(0, 0)?.code, 'br');
      expect(position.board[0][0]?.code, 'br');
      expect(() => position.board[0][0] = null, throwsUnsupportedError);
      expect(() => position.board[0].add(null), throwsUnsupportedError);
      expect(() => position.board.clear(), throwsUnsupportedError);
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
      expect(
        () => FenCodec.parse('0k7/9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
    });

    test('rejects consecutive FEN empty-square digits', () {
      expect(
        () => FenCodec.parse('12k5/9/9/9/9/9/9/9/9/9 w'),
        throwsFormatException,
      );
      expect(
        () => FenCodec.parse('111111111/9/9/9/9/9/9/9/9/9 w'),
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
