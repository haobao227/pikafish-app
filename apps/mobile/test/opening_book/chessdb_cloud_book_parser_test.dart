import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/opening_book/data/chessdb_cloud_book_parser.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_candidate.dart';

void main() {
  group('parseChessDbCloudBookResponse', () {
    test(
      'parses move rows and tolerates unknown scores and null terminators',
      () {
        final result = parseChessDbCloudBookResponse(
          'move:c3c4,score:1,rank:2,note:! (44-02),winrate:50.08|'
          'move:e0e1,score:??,rank:0,note:? (??-??)\u0000',
        );

        expect(result.kind, CloudBookResultKind.moves);
        expect(result.candidates, hasLength(2));
        expect(result.candidates.first.move, 'c3c4');
        expect(result.candidates.first.scoreCp, 1);
        expect(result.candidates.first.rawScore, '1');
        expect(result.candidates.first.rank, 2);
        expect(result.candidates.first.winrate, 50.08);
        expect(result.candidates.first.note, '! (44-02)');
        expect(result.candidates[1].move, 'e0e1');
        expect(result.candidates[1].scoreCp, isNull);
        expect(result.candidates[1].rawScore, '??');
        expect(result.candidates[1].rank, 0);
        expect(result.candidates[1].winrate, isNull);
      },
    );

    test('maps chessdb status responses', () {
      expect(
        parseChessDbCloudBookResponse('unknown').kind,
        CloudBookResultKind.unknown,
      );
      expect(
        parseChessDbCloudBookResponse('nobestmove').kind,
        CloudBookResultKind.noBestMove,
      );
      expect(
        parseChessDbCloudBookResponse('invalid board').kind,
        CloudBookResultKind.invalidBoard,
      );
      expect(
        parseChessDbCloudBookResponse('checkmate').kind,
        CloudBookResultKind.checkmate,
      );
      expect(
        parseChessDbCloudBookResponse('stalemate').kind,
        CloudBookResultKind.stalemate,
      );
    });

    test('parses endgame book best move responses', () {
      final result = parseChessDbCloudBookResponse('egtb:c3c4\u0000');

      expect(result.kind, CloudBookResultKind.moves);
      expect(result.candidates, hasLength(1));
      expect(result.candidates.single.move, 'c3c4');
      expect(result.candidates.single.isEndgameRecommendation, isTrue);
    });
  });
}
