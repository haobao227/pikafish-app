import 'fen_codec.dart';
import 'position_state.dart';

class PositionTextParser {
  const PositionTextParser._();

  static PositionState parse(String text) {
    return FenCodec.parse(_extractFen(text));
  }

  static String _extractFen(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Position text is empty');
    }

    final labelledFen = RegExp(
      r'^fen\s*[:\uFF1A]?\s*(.+)$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(trimmed);
    final candidate = labelledFen?.group(1)?.trim() ?? _stripUciPrefix(trimmed);
    final fields = candidate.split(RegExp(r'\s+'));
    final movesIndex = fields.indexWhere(
      (field) => field.toLowerCase() == 'moves',
    );
    final fenFields = movesIndex == -1 ? fields : fields.take(movesIndex);
    final normalized = fenFields.take(2).toList();
    if (normalized.length != 2) {
      throw const FormatException('Position text does not contain FEN');
    }

    return '${normalized[0]} ${normalized[1]}';
  }

  static String _stripUciPrefix(String text) {
    final lowerText = text.toLowerCase();
    const prefix = 'position fen ';
    if (lowerText.startsWith(prefix)) {
      return text.substring(prefix.length).trim();
    }

    return text;
  }
}
