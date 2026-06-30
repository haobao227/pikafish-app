import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/move_rules.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';

void main() {
  group('MoveRules', () {
    BoardSquare sq(int file, int rank) => BoardSquare(file, rank);

    bool legal(String fen, BoardSquare from, BoardSquare to) {
      return MoveRules.isLegalMove(FenCodec.parse(fen), from, to);
    }

    test('rejects out-of-board squares and empty origins', () {
      const fen = '3k5/9/9/9/9/9/9/9/9/4K4 w';

      expect(legal(fen, sq(-1, 9), sq(0, 9)), isFalse);
      expect(legal(fen, sq(4, 9), sq(9, 9)), isFalse);
      expect(legal(fen, sq(0, 0), sq(0, 1)), isFalse);
    });

    test('rejects capturing a friendly piece', () {
      const fen = '3k5/9/9/9/9/9/9/9/9/R3K4 w';

      expect(legal(fen, sq(0, 9), sq(4, 9)), isFalse);
    });

    test('allows rook to move in a clear straight line', () {
      const fen = '3k5/9/9/9/9/9/9/9/9/R3K4 w';

      expect(legal(fen, sq(0, 9), sq(0, 0)), isTrue);
    });

    test('rejects rook moves blocked by an intervening piece', () {
      const fen = '3k5/9/9/9/9/P8/9/9/9/R3K4 w';

      expect(legal(fen, sq(0, 9), sq(0, 0)), isFalse);
    });

    test('allows cannon to capture with exactly one screen', () {
      const fen = '1r1k5/9/9/1P7/9/9/9/1C7/9/4K4 w';

      expect(legal(fen, sq(1, 7), sq(1, 0)), isTrue);
    });

    test('rejects cannon captures with no screen or two screens', () {
      const noScreen = '1r1k5/9/9/9/9/9/9/1C7/9/4K4 w';
      const twoScreens = '1r1k5/9/9/1P7/9/1P7/9/1C7/9/4K4 w';

      expect(legal(noScreen, sq(1, 7), sq(1, 0)), isFalse);
      expect(legal(twoScreens, sq(1, 7), sq(1, 0)), isFalse);
    });

    test('allows cannon to move without capture on a clear straight line', () {
      const fen = '3k5/9/9/9/9/9/9/1C7/9/4K4 w';

      expect(legal(fen, sq(1, 7), sq(1, 4)), isTrue);
    });

    test('rejects a knight move when the horse leg is blocked', () {
      const fen = '3k5/9/9/9/9/9/9/9/1P7/1N2K4 w';

      expect(legal(fen, sq(1, 9), sq(2, 7)), isFalse);
    });

    test('allows an unblocked knight move', () {
      const fen = '3k5/9/9/9/9/9/9/9/9/1N2K4 w';

      expect(legal(fen, sq(1, 9), sq(2, 7)), isTrue);
    });

    test('keeps kings and advisors inside their palaces', () {
      const redKing = '3k5/9/9/9/9/9/9/9/4K4/9 w';
      const redAdvisor = '3k5/9/9/9/9/9/9/3A5/9/4K4 w';
      const blackKing = '4k4/9/9/9/9/9/9/9/9/3K5 w';

      expect(legal(redKing, sq(4, 8), sq(4, 7)), isTrue);
      expect(legal(redKing, sq(4, 8), sq(4, 6)), isFalse);
      expect(legal(redAdvisor, sq(3, 7), sq(2, 6)), isFalse);
      expect(legal(blackKing, sq(4, 0), sq(4, 3)), isFalse);
    });

    test('enforces bishop river and eye rules', () {
      const canMove = '3k5/9/9/9/9/9/9/9/2B6/4K4 w';
      const crossesRiver = '3k5/9/9/9/9/4B4/9/9/9/4K4 w';
      const eyeBlocked = '3k5/9/9/9/9/9/9/3P5/2B6/4K4 w';

      expect(legal(canMove, sq(2, 8), sq(4, 6)), isTrue);
      expect(legal(crossesRiver, sq(4, 5), sq(2, 3)), isFalse);
      expect(legal(eyeBlocked, sq(2, 8), sq(4, 6)), isFalse);
    });

    test('enforces pawn forward, river, and no-retreat rules', () {
      const beforeRiver = '3k5/9/9/9/9/9/4P4/9/9/4K4 w';
      const afterRiver = '3k5/9/9/9/4P4/9/9/9/9/4K4 w';
      const blackAfterRiver = '3k5/9/9/9/9/4p4/9/9/9/4K4 w';

      expect(legal(beforeRiver, sq(4, 6), sq(5, 6)), isFalse);
      expect(legal(beforeRiver, sq(4, 6), sq(4, 5)), isTrue);
      expect(legal(afterRiver, sq(4, 4), sq(5, 4)), isTrue);
      expect(legal(afterRiver, sq(4, 4), sq(4, 5)), isFalse);
      expect(legal(blackAfterRiver, sq(4, 5), sq(3, 5)), isTrue);
      expect(legal(blackAfterRiver, sq(4, 5), sq(4, 4)), isFalse);
    });

    test('rejects moving the only blocker away from facing kings', () {
      const fen = '4k4/9/9/9/9/4R4/9/9/9/4K4 w';

      expect(legal(fen, sq(4, 5), sq(3, 5)), isFalse);
    });

    test('rejects a king move that creates facing kings', () {
      const fen = '4k4/9/9/9/9/9/9/9/3K5/9 w';

      expect(legal(fen, sq(3, 8), sq(4, 8)), isFalse);
    });

    test('rejects moves that leave the moving side in check', () {
      const kingMovesIntoRookFile = '3rk4/9/9/9/9/9/9/9/9/4K4 w';
      const kingCapturesScreenAndExposesRook = '3rk4/9/9/9/9/9/9/9/9/3cK4 w';

      expect(legal(kingMovesIntoRookFile, sq(4, 9), sq(3, 9)), isFalse);
      expect(
        MoveRules.isLegalShapeMove(
          FenCodec.parse(kingMovesIntoRookFile),
          sq(4, 9),
          sq(3, 9),
        ),
        isTrue,
      );
      expect(
        MoveRules.leavesMovingSideInCheck(
          FenCodec.parse(kingMovesIntoRookFile),
          sq(4, 9),
          sq(3, 9),
        ),
        isTrue,
      );

      expect(
        legal(kingCapturesScreenAndExposesRook, sq(4, 9), sq(3, 9)),
        isFalse,
      );
    });

    test('detects checkmate for either side', () {
      const blackCheckmated = '4k4/3PRP3/9/9/9/9/9/9/9/4K4 b';
      const redCheckmated = '4k4/9/9/9/9/9/9/9/3prp3/4K4 w';

      expect(
        MoveRules.isKingInCheck(
          FenCodec.parse(blackCheckmated),
          PieceColor.black,
        ),
        isTrue,
      );
      expect(
        MoveRules.isCheckmate(
          FenCodec.parse(blackCheckmated),
          PieceColor.black,
        ),
        isTrue,
      );
      expect(
        MoveRules.isCheckmate(FenCodec.parse(redCheckmated), PieceColor.red),
        isTrue,
      );
    });

    test(
      'does not reject legal shape moves only because kings are missing',
      () {
        const fen = '9/9/9/9/9/9/9/9/9/R8 w';

        expect(legal(fen, sq(0, 9), sq(0, 0)), isTrue);
      },
    );
  });
}
