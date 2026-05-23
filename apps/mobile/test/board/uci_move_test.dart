import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/domain/uci_move.dart';

void main() {
  group('UciMove', () {
    test('parses coordinate move notation', () {
      final move = UciMove.parse('h2e2');

      expect(move.from, const BoardSquare(file: 7, rank: 2));
      expect(move.to, const BoardSquare(file: 4, rank: 2));
      expect(move.toString(), 'h2e2');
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
