import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';

void main() {
  group('PositionState', () {
    test('moves a piece immutably and toggles the side to move', () {
      final position = FenCodec.parse(
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      );

      final moved = position.movePiece(
        const BoardSquare(7, 7),
        const BoardSquare(4, 7),
      );

      expect(
        position.pieceAt(7, 7),
        const Piece(PieceColor.red, PieceRole.cannon),
      );
      expect(position.sideToMove, SideToMove.red);
      expect(moved.pieceAt(7, 7), isNull);
      expect(
        moved.pieceAt(4, 7),
        const Piece(PieceColor.red, PieceRole.cannon),
      );
      expect(moved.sideToMove, SideToMove.black);
    });
  });
}
