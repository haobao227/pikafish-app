import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/opening_book/data/cloud_opening_book_repository.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_candidate.dart';

void main() {
  group('CloudOpeningBookRepository', () {
    late HttpServer server;
    late Uri endpoint;
    final seenRequests = <Uri>[];

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      endpoint = Uri.parse(
        'http://${server.address.host}:${server.port}/chessdb.php',
      );
      seenRequests.clear();
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test(
      'queries chessdb queryall with current fen and parses response',
      () async {
        const fen =
            'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
        final responseFuture = server.first.then((request) {
          seenRequests.add(request.uri);
          request.response
            ..statusCode = HttpStatus.ok
            ..write('move:c3c4,score:1,rank:2,note:!,winrate:50.08');
          return request.response.close();
        });

        final repository = CloudOpeningBookRepository(
          endpoint: endpoint,
          timeout: const Duration(seconds: 2),
        );

        final result = await repository.queryAll(fen);
        await responseFuture;

        expect(result.kind, CloudBookResultKind.moves);
        expect(result.candidates.single.move, 'c3c4');
        expect(seenRequests.single.queryParameters['action'], 'queryall');
        expect(seenRequests.single.queryParameters['board'], fen);
        expect(seenRequests.single.queryParameters['learn'], '0');
        expect(seenRequests.single.queryParameters['showall'], '0');
      },
    );

    test(
      'queries chessdb endgame best move and marks it as endgame recommendation',
      () async {
        const fen = '9/9/9/9/9/9/9/4K4/9/4k4 w';
        final responseFuture = server.first.then((request) {
          seenRequests.add(request.uri);
          request.response
            ..statusCode = HttpStatus.ok
            ..write('egtb:e1e2');
          return request.response.close();
        });

        final repository = CloudOpeningBookRepository(
          endpoint: endpoint,
          timeout: const Duration(seconds: 2),
        );

        final result = await repository.queryEndgameBest(fen);
        await responseFuture;

        expect(result.kind, CloudBookResultKind.moves);
        expect(result.candidates.single.move, 'e1e2');
        expect(result.candidates.single.isEndgameRecommendation, isTrue);
        expect(result.candidates.single.endgameMetric, 'dtm');
        expect(seenRequests.single.queryParameters['action'], 'querybest');
        expect(seenRequests.single.queryParameters['board'], fen);
        expect(seenRequests.single.queryParameters['endgame'], '1');
        expect(seenRequests.single.queryParameters['egtbmetric'], 'dtm');
        expect(seenRequests.single.queryParameters['learn'], '0');
      },
    );

    test(
      'merges duplicate regular and endgame candidates into one marked row',
      () async {
        const fen =
            'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
        final responseFuture = server.take(2).map((request) {
          seenRequests.add(request.uri);
          final action = request.uri.queryParameters['action'];
          request.response.statusCode = HttpStatus.ok;
          if (action == 'queryall') {
            request.response.write(
              'move:c3c4,score:1,rank:2,note:!,winrate:50.08',
            );
          } else {
            request.response.write('egtb:c3c4');
          }
          request.response.close();
          return request.uri;
        }).toList();

        final repository = CloudOpeningBookRepository(
          endpoint: endpoint,
          timeout: const Duration(seconds: 2),
        );

        final result = await repository.queryCandidates(
          fen,
          includeKnownMoves: true,
          includeEndgameBook: true,
        );
        await responseFuture;

        expect(result.kind, CloudBookResultKind.moves);
        expect(result.candidates, hasLength(1));
        expect(result.candidates.single.move, 'c3c4');
        expect(result.candidates.single.scoreCp, 1);
        expect(result.candidates.single.isEndgameRecommendation, isTrue);
        expect(
          seenRequests.map((uri) => uri.queryParameters['action']).toSet(),
          {'queryall', 'querybest'},
        );
      },
    );
  });
}
