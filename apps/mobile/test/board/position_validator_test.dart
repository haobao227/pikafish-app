import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/position_validator.dart';

void main() {
  group('PositionValidator', () {
    const startingFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    test('accepts the Xiangqi starting position', () {
      final result = PositionValidator.validate(FenCodec.parse(startingFen));

      expect(result.isValid, isTrue);
      expect(result.errors, isEmpty);
    });

    test('reports missing red and black kings', () {
      final result = PositionValidator.validate(
        FenCodec.parse('9/9/9/9/9/9/9/9/9/9 w'),
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        containsAll(['red_king_count', 'black_king_count']),
      );
    });

    test('reports multiple red kings', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/9/9/9/9/9/3KK4 w'),
      );

      expect(result.errors, contains('red_king_count'));
    });

    test('reports multiple black kings', () {
      final result = PositionValidator.validate(
        FenCodec.parse('3kk4/9/9/9/9/9/9/9/9/4K4 w'),
      );

      expect(result.errors, contains('black_king_count'));
    });

    test('reports facing kings on an open file', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/9/9/9/9/9/4K4 w'),
      );

      expect(result.isValid, isFalse);
      expect(result.errors, contains('facing_kings'));
    });

    test('allows kings on the same file when a piece is between them', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/4P4/9/9/9/9/4K4 w'),
      );

      expect(result.errors, isNot(contains('facing_kings')));
    });

    test('reports too many red rooks', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/4p4/9/9/9/9/RRBAKABRR w'),
      );

      expect(result.isValid, isFalse);
      expect(result.errors, contains('red_rook_count'));
      expect(PositionValidator.messageFor('red_rook_count'), '红方车数量不能超过 2 个');
    });

    test('reports too many black cannons', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/cccc5/9/4p4/9/9/9/9/4K4 w'),
      );

      expect(result.isValid, isFalse);
      expect(result.errors, contains('black_cannon_count'));
      expect(
        PositionValidator.messageFor('black_cannon_count'),
        '黑方炮数量不能超过 2 个',
      );
    });

    test('reports king outside palace', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/4p4/9/9/9/9/K8 w'),
      );

      expect(result.errors, contains('red_king_position'));
    });

    test('reports advisor outside legal palace points', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/4p4/9/9/9/9/4AK3 w'),
      );

      expect(result.errors, contains('red_advisor_position'));
    });

    test('reports bishop crossing the river', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/4B4/9/9/9/9/4K4 w'),
      );

      expect(result.errors, contains('red_bishop_position'));
    });

    test('keeps reporting facing kings with localized message', () {
      final result = PositionValidator.validate(
        FenCodec.parse('4k4/9/9/9/9/9/9/9/9/4K4 w'),
      );

      expect(result.errors, contains('facing_kings'));
      expect(PositionValidator.messageFor('facing_kings'), '红帅和黑将不能直接照面');
    });
  });
}
