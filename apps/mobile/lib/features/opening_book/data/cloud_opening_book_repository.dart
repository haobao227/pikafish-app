import 'dart:convert';
import 'dart:io';

import '../domain/opening_book_candidate.dart';
import 'chessdb_cloud_book_parser.dart';

class CloudOpeningBookRepository {
  CloudOpeningBookRepository({
    required this.endpoint,
    required this.timeout,
    HttpClient Function()? clientFactory,
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  final Uri endpoint;
  final Duration timeout;
  final HttpClient Function() _clientFactory;

  Future<CloudBookQueryResult> queryAll(String fen) async {
    return _request(_queryAllUri(fen));
  }

  Future<CloudBookQueryResult> queryEndgameBest(
    String fen, {
    String egtbMetric = 'dtm',
  }) async {
    final result = await _request(_queryEndgameBestUri(fen, egtbMetric));
    return _withEndgameMetric(result, egtbMetric);
  }

  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    final futures = <Future<CloudBookQueryResult>>[];
    if (includeKnownMoves) {
      futures.add(queryAll(fen));
    }
    if (includeEndgameBook) {
      futures.add(queryEndgameBest(fen));
    }
    if (futures.isEmpty) {
      return const CloudBookQueryResult.status(CloudBookResultKind.unknown);
    }
    return _mergeResults(await Future.wait(futures));
  }

  Future<CloudBookQueryResult> _request(Uri uri) async {
    final client = _clientFactory()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      final response = await request.close().timeout(timeout);
      final text = await utf8.decodeStream(response).timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CloudOpeningBookException('云库请求失败：HTTP ${response.statusCode}');
      }
      return parseChessDbCloudBookResponse(text);
    } on CloudOpeningBookException {
      rethrow;
    } on Object catch (error) {
      throw CloudOpeningBookException('云库请求失败：$error');
    } finally {
      client.close(force: true);
    }
  }

  Uri _queryAllUri(String fen) {
    final queryParameters = Map<String, String>.from(endpoint.queryParameters)
      ..addAll({
        'action': 'queryall',
        'board': fen,
        'learn': '0',
        'showall': '0',
      });
    return endpoint.replace(queryParameters: queryParameters);
  }

  Uri _queryEndgameBestUri(String fen, String egtbMetric) {
    final queryParameters = Map<String, String>.from(endpoint.queryParameters)
      ..addAll({
        'action': 'querybest',
        'board': fen,
        'endgame': '1',
        'egtbmetric': egtbMetric,
        'learn': '0',
      });
    return endpoint.replace(queryParameters: queryParameters);
  }
}

CloudBookQueryResult _withEndgameMetric(
  CloudBookQueryResult result,
  String egtbMetric,
) {
  if (result.kind != CloudBookResultKind.moves) {
    return result;
  }
  return CloudBookQueryResult.moves(
    result.candidates
        .map(
          (candidate) => candidate.isEndgameRecommendation
              ? candidate.copyWith(endgameMetric: egtbMetric)
              : candidate,
        )
        .toList(growable: false),
  );
}

CloudBookQueryResult _mergeResults(List<CloudBookQueryResult> results) {
  final byMove = <String, OpeningBookCandidate>{};
  for (final result in results) {
    if (result.kind != CloudBookResultKind.moves) {
      continue;
    }
    for (final candidate in result.candidates) {
      final existing = byMove[candidate.move];
      byMove[candidate.move] = existing == null
          ? candidate
          : _mergeCandidate(existing, candidate);
    }
  }
  if (byMove.isNotEmpty) {
    return CloudBookQueryResult.moves(List.unmodifiable(byMove.values));
  }

  for (final kind in [
    CloudBookResultKind.invalidBoard,
    CloudBookResultKind.checkmate,
    CloudBookResultKind.stalemate,
    CloudBookResultKind.noBestMove,
  ]) {
    if (results.any((result) => result.kind == kind)) {
      return CloudBookQueryResult.status(kind);
    }
  }
  return const CloudBookQueryResult.status(CloudBookResultKind.unknown);
}

OpeningBookCandidate _mergeCandidate(
  OpeningBookCandidate first,
  OpeningBookCandidate second,
) {
  return first.copyWith(
    isEndgameRecommendation:
        first.isEndgameRecommendation || second.isEndgameRecommendation,
    endgameMetric: first.endgameMetric ?? second.endgameMetric,
  );
}

class CloudOpeningBookException implements Exception {
  const CloudOpeningBookException(this.message);

  final String message;

  @override
  String toString() => message;
}
