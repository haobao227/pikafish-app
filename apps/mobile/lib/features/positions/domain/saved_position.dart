class SavedPosition {
  const SavedPosition({required this.fen});

  factory SavedPosition.fromJson(Map<String, dynamic> json) {
    final fen = json['fen'];
    if (fen is String) {
      return SavedPosition(fen: fen);
    }
    throw const FormatException('Expected string field "fen"');
  }

  final String fen;

  Map<String, dynamic> toJson() {
    return {'fen': fen};
  }
}
