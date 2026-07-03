import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/piece_label_mapper.dart';

void main() {
  group('PieceLabelMapper', () {
    test('maps all supported model labels to pieces', () {
      const mapper = PieceLabelMapper();

      expect(
        mapper.pieceForLabel('red_king'),
        const Piece(PieceColor.red, PieceRole.king),
      );
      expect(
        mapper.pieceForLabel('red_advisor'),
        const Piece(PieceColor.red, PieceRole.advisor),
      );
      expect(
        mapper.pieceForLabel('red_bishop'),
        const Piece(PieceColor.red, PieceRole.bishop),
      );
      expect(
        mapper.pieceForLabel('red_knight'),
        const Piece(PieceColor.red, PieceRole.knight),
      );
      expect(
        mapper.pieceForLabel('red_rook'),
        const Piece(PieceColor.red, PieceRole.rook),
      );
      expect(
        mapper.pieceForLabel('red_cannon'),
        const Piece(PieceColor.red, PieceRole.cannon),
      );
      expect(
        mapper.pieceForLabel('red_pawn'),
        const Piece(PieceColor.red, PieceRole.pawn),
      );
      expect(
        mapper.pieceForLabel('black_king'),
        const Piece(PieceColor.black, PieceRole.king),
      );
      expect(
        mapper.pieceForLabel('black_advisor'),
        const Piece(PieceColor.black, PieceRole.advisor),
      );
      expect(
        mapper.pieceForLabel('black_bishop'),
        const Piece(PieceColor.black, PieceRole.bishop),
      );
      expect(
        mapper.pieceForLabel('black_knight'),
        const Piece(PieceColor.black, PieceRole.knight),
      );
      expect(
        mapper.pieceForLabel('black_rook'),
        const Piece(PieceColor.black, PieceRole.rook),
      );
      expect(
        mapper.pieceForLabel('black_cannon'),
        const Piece(PieceColor.black, PieceRole.cannon),
      );
      expect(
        mapper.pieceForLabel('black_pawn'),
        const Piece(PieceColor.black, PieceRole.pawn),
      );
    });

    test('rejects unknown labels', () {
      const mapper = PieceLabelMapper();

      expect(mapper.pieceForLabel('red_elephant'), isNull);
      expect(mapper.pieceForLabel(''), isNull);
    });
  });
}
