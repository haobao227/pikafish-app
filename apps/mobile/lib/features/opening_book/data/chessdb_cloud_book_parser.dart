import '../domain/opening_book_candidate.dart';

CloudBookQueryResult parseChessDbCloudBookResponse(String text) {
  final normalized = text.replaceAll('\u0000', '').trim();
  return switch (normalized) {
    '' ||
    'unknown' => const CloudBookQueryResult.status(CloudBookResultKind.unknown),
    'nobestmove' => const CloudBookQueryResult.status(
      CloudBookResultKind.noBestMove,
    ),
    'invalid board' => const CloudBookQueryResult.status(
      CloudBookResultKind.invalidBoard,
    ),
    'checkmate' => const CloudBookQueryResult.status(
      CloudBookResultKind.checkmate,
    ),
    'stalemate' => const CloudBookQueryResult.status(
      CloudBookResultKind.stalemate,
    ),
    _ => _parseMoveRows(normalized),
  };
}

CloudBookQueryResult _parseMoveRows(String text) {
  final candidates = <OpeningBookCandidate>[];
  for (final row in text.split('|')) {
    final fields = _parseFields(row);
    final move = fields['move'] ?? fields['egtb'] ?? fields['search'];
    if (move == null || !RegExp(r'^[a-i][0-9][a-i][0-9]$').hasMatch(move)) {
      continue;
    }
    final rawScore = fields['score'];
    candidates.add(
      OpeningBookCandidate(
        move: move,
        rawScore: rawScore,
        scoreCp: rawScore == null ? null : int.tryParse(rawScore),
        rank: int.tryParse(fields['rank'] ?? ''),
        winrate: double.tryParse(fields['winrate'] ?? ''),
        note: fields['note'],
        isEndgameRecommendation: fields.containsKey('egtb'),
      ),
    );
  }

  if (candidates.isEmpty) {
    return const CloudBookQueryResult.status(CloudBookResultKind.unknown);
  }
  return CloudBookQueryResult.moves(List.unmodifiable(candidates));
}

Map<String, String> _parseFields(String row) {
  final fields = <String, String>{};
  for (final part in row.split(',')) {
    final separator = part.indexOf(':');
    if (separator <= 0) {
      continue;
    }
    final key = part.substring(0, separator).trim();
    final value = part.substring(separator + 1).trim();
    if (key.isNotEmpty) {
      fields[key] = value;
    }
  }
  return fields;
}
