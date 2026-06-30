import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/uci_info_parser.dart';

void main() {
  group('parseUciInfoLine', () {
    test('parses centipawn info lines with principal variation', () {
      const raw =
          'info depth 29 seldepth 38 multipv 2 score cp 78 nodes 266112000 nps 49463000 time 5400 pv h2e2 h9g7 b0c2';

      final parsed = parseUciInfoLine(raw);

      expect(parsed?.raw, raw);
      expect(parsed?.depth, 29);
      expect(parsed?.multipv, 2);
      expect(parsed?.scoreCp, 78);
      expect(parsed?.mate, isNull);
      expect(parsed?.nodes, 266112000);
      expect(parsed?.nps, 49463000);
      expect(parsed?.elapsedMs, 5400);
      expect(parsed?.pv, ['h2e2', 'h9g7', 'b0c2']);
    });

    test('parses mate scores and defaults missing multipv to one', () {
      final parsed = parseUciInfoLine('info depth 12 score mate 3 pv h2e2');

      expect(parsed?.depth, 12);
      expect(parsed?.multipv, 1);
      expect(parsed?.scoreCp, isNull);
      expect(parsed?.mate, 3);
      expect(parsed?.pv, ['h2e2']);
    });

    test('ignores non info lines and invalid multipv values', () {
      expect(parseUciInfoLine('readyok'), isNull);
      expect(parseUciInfoLine('info multipv 0 score cp 78 pv h2e2'), isNull);
      expect(parseUciInfoLine('info multipv 6 score cp 78 pv h2e2')?.multipv, 6);
      expect(parseUciInfoLine('info multipv 7 score cp 78 pv h2e2'), isNull);
    });
  });
}
