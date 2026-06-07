import '../../analysis/data/chinese_move_notation.dart';
import '../../board/domain/fen_codec.dart';
import '../../board/domain/move_rules.dart';
import '../../board/domain/piece.dart';
import '../../board/domain/position_state.dart';
import '../../board/domain/square.dart';
import '../../board/domain/uci_move.dart';
import '../domain/game_node.dart';
import '../domain/game_record.dart';
import '../domain/game_record_tree.dart';
import 'pfc_codec.dart';

class ClipboardRecordCodec {
  const ClipboardRecordCodec._();

  static String copyPositionText(PositionState position) {
    return FenCodec.writeFull(position);
  }

  static String copyGameText(GameRecord record) {
    final lines = <String>['[FEN "${_fullFen(record.initialFen)}"]'];
    final mainline = _mainline(record);
    for (var index = 0; index < mainline.length; index += 2) {
      final moveNumber = index ~/ 2 + 1;
      lines.add(' $moveNumber. ${mainline[index].moveText}');
      if (index + 1 < mainline.length) {
        lines.add('    ${mainline[index + 1].moveText}');
      }
    }
    lines.add(' *');
    return lines.join('\n');
  }

  static ClipboardPasteResult parsePasteText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Clipboard text is empty');
    }

    if (trimmed.startsWith('{')) {
      return ClipboardPasteResult(record: PfcCodec.decode(trimmed));
    }

    try {
      final position = FenCodec.parse(trimmed);
      return ClipboardPasteResult(
        record: GameRecordTree.initial(position).record,
      );
    } on FormatException {
      return ClipboardPasteResult(record: _parseChineseGameText(trimmed));
    }
  }

  static List<GameNode> _mainline(GameRecord record) {
    final nodes = <GameNode>[];
    var nextId = record.nodes[record.rootNodeId]?.mainChildId;
    while (nextId != null) {
      final node = record.nodes[nextId];
      if (node == null) {
        throw StateError('Missing mainline node: $nextId');
      }
      nodes.add(node);
      nextId = node.mainChildId;
    }
    return nodes;
  }

  static String _fullFen(String fen) {
    return FenCodec.writeFull(FenCodec.parse(fen));
  }

  static GameRecord _parseChineseGameText(String text) {
    final normalized = _normalizeFullWidthDigits(text);
    final fenMatch = RegExp(r'\[FEN\s+"([^"]+)"\]').firstMatch(normalized);
    if (fenMatch == null) {
      throw const FormatException('Chinese game text must contain FEN header');
    }

    final initialFen = fenMatch.group(1)!;
    var tree = GameRecordTree.initial(FenCodec.parse(initialFen));
    final movesText = normalized
        .replaceFirst(fenMatch.group(0)!, ' ')
        .replaceAll(RegExp(r'\b\d+\.'), ' ')
        .replaceAll('*', ' ');
    final tokens = movesText
        .split(RegExp(r'\s+'))
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .toList(growable: false);

    for (final token in tokens) {
      final uci = _resolveChineseMove(tree.currentPosition, token);
      tree = tree.addMove(uci);
    }
    return tree.record;
  }

  static String _resolveChineseMove(PositionState position, String token) {
    final matches = <String>[];
    for (final uci in _legalUciMoves(position)) {
      try {
        final converted = uciMoveToChinese(position, uci);
        if (converted.notation == token) {
          matches.add(uci);
        }
      } on FormatException {
        // Ignore candidates that cannot be represented in Chinese notation.
      }
    }

    if (matches.length == 1) {
      return matches.single;
    }
    if (matches.isEmpty) {
      throw FormatException('Cannot resolve Chinese move: $token');
    }
    throw FormatException('Ambiguous Chinese move: $token');
  }

  static Iterable<String> _legalUciMoves(PositionState position) sync* {
    for (var fromRank = 0; fromRank < BoardSquare.rankCount; fromRank += 1) {
      for (var fromFile = 0; fromFile < BoardSquare.fileCount; fromFile += 1) {
        final from = BoardSquare(fromFile, fromRank);
        final piece = position.pieceAt(fromFile, fromRank);
        if (piece == null || !_isSideToMovePiece(position, piece)) {
          continue;
        }

        for (var toRank = 0; toRank < BoardSquare.rankCount; toRank += 1) {
          for (var toFile = 0; toFile < BoardSquare.fileCount; toFile += 1) {
            final to = BoardSquare(toFile, toRank);
            if (MoveRules.isLegalMove(position, from, to)) {
              yield UciMove(from: from, to: to).toString();
            }
          }
        }
      }
    }
  }

  static bool _isSideToMovePiece(PositionState position, Piece piece) {
    return switch (position.sideToMove) {
      SideToMove.red => piece.color == PieceColor.red,
      SideToMove.black => piece.color == PieceColor.black,
    };
  }

  static String _normalizeFullWidthDigits(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0xFF10 && rune <= 0xFF19) {
        buffer.writeCharCode(0x30 + rune - 0xFF10);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}

class ClipboardPasteResult {
  const ClipboardPasteResult({required this.record});

  final GameRecord record;
}
