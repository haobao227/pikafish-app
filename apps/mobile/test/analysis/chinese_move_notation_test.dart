import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/chinese_move_notation.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';

void main() {
  group('pvToChineseMoves', () {
    const startFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    test('converts common red opening moves from UCI coordinates', () {
      expect(pvToChineseMoves(startFen, ['h2e2']), ['炮二平五']);
      expect(pvToChineseMoves(startFen, ['b0c2']), ['马八进七']);
      expect(pvToChineseMoves(startFen, ['c3c4']), ['兵七进一']);
    });

    test('updates the board while converting a principal variation', () {
      expect(pvToChineseMoves(startFen, ['h2e2', 'h9g7', 'b0c2']), [
        '炮二平五',
        '马8进7',
        '马八进七',
      ]);
    });

    test('uses front and back prefixes for same-file pieces', () {
      const stackedRooksFen = '9/9/9/9/9/9/9/R8/9/R8 w';

      expect(pvToChineseMoves(stackedRooksFen, ['a2a3']), ['前车进一']);
      expect(pvToChineseMoves(stackedRooksFen, ['a0a1']), ['后车进一']);
    });

    test('falls back to UCI text for malformed or unplayable moves', () {
      expect(pvToChineseMoves(startFen, ['zzzz', 'a4a5']), ['zzzz', 'a4a5']);
    });

    test('converts one UCI move and returns the resulting position', () {
      final position = FenCodec.parse(startFen);

      final converted = uciMoveToChinese(position, 'h2e2');

      expect(converted.notation, '炮二平五');
      expect(converted.move.toString(), 'h2e2');
      expect(converted.position.sideToMove, SideToMove.black);
      expect(converted.position.pieceAt(4, 7)?.code, 'rc');
    });
  });
}
