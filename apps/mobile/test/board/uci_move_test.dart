import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/domain/uci_move.dart';

void main() {
  group('UciMove', () {
    test('parses coordinate move notation', () {
      final move = UciMove.parse('h2e2');

      expect(move.from, const BoardSquare(7, 7));
      expect(move.to, const BoardSquare(4, 7));
      expect(move.toString(), 'h2e2');
    });

    test('maps UCI rank zero to the red home rank', () {
      final move = UciMove.parse('c3c4');

      expect(move.from, const BoardSquare(2, 6));
      expect(move.to, const BoardSquare(2, 5));
      expect(move.toString(), 'c3c4');
    });

    test('supports the planned positional square constructor', () {
      const square = BoardSquare(0, 9);

      expect(square.file, 0);
      expect(square.rank, 9);
      expect(square.isInsideBoard, isTrue);
    });

    test('rejects move strings with invalid length', () {
      expect(() => UciMove.parse('h2e'), throwsFormatException);
      expect(() => UciMove.parse('h2e2q'), throwsFormatException);
    });

    test('rejects files outside the Xiangqi board', () {
      expect(() => UciMove.parse('j0e2'), throwsFormatException);
    });

    test('rejects illegal coordinate characters', () {
      expect(() => UciMove.parse('H2e2'), throwsFormatException);
      expect(() => UciMove.parse('hxe2'), throwsFormatException);
    });
  });
}
