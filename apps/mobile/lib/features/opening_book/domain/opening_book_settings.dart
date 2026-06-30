class OpeningBookSettings {
  const OpeningBookSettings({
    this.useCloudEngineOpeningBook = true,
    this.useCloudBook = true,
    this.cloudBookUrl = defaultCloudBookUrl,
    this.timeoutSeconds = 2,
    this.preferCloudBook = false,
    this.useKnownMoves = true,
    this.useEndgameBook = true,
    this.useCandidateMoves = false,
    this.outOfBookPlyLimit = 5,
  });

  const OpeningBookSettings.defaults()
    : useCloudEngineOpeningBook = true,
      useCloudBook = true,
      cloudBookUrl = defaultCloudBookUrl,
      timeoutSeconds = 2,
      preferCloudBook = false,
      useKnownMoves = true,
      useEndgameBook = true,
      useCandidateMoves = false,
      outOfBookPlyLimit = 5;

  factory OpeningBookSettings.fromJson(Map<String, dynamic> json) {
    const defaults = OpeningBookSettings.defaults();
    return OpeningBookSettings(
      useCloudEngineOpeningBook: _boolField(
        json,
        'useCloudEngineOpeningBook',
        defaults.useCloudEngineOpeningBook,
      ),
      useCloudBook: _boolField(json, 'useCloudBook', defaults.useCloudBook),
      cloudBookUrl: _stringField(json, 'cloudBookUrl', defaults.cloudBookUrl),
      timeoutSeconds: _boundedIntField(
        json,
        'timeoutSeconds',
        defaults.timeoutSeconds,
        min: 1,
        max: 30,
      ),
      preferCloudBook: _boolField(
        json,
        'preferCloudBook',
        defaults.preferCloudBook,
      ),
      useKnownMoves: _boolField(json, 'useKnownMoves', defaults.useKnownMoves),
      useEndgameBook: _boolField(
        json,
        'useEndgameBook',
        defaults.useEndgameBook,
      ),
      useCandidateMoves: _boolField(
        json,
        'useCandidateMoves',
        defaults.useCandidateMoves,
      ),
      outOfBookPlyLimit: _boundedIntField(
        json,
        'outOfBookPlyLimit',
        defaults.outOfBookPlyLimit,
        min: 0,
        max: 200,
      ),
    );
  }

  static const defaultCloudBookUrl = 'http://www.chessdb.cn/chessdb.php';

  final bool useCloudEngineOpeningBook;
  final bool useCloudBook;
  final String cloudBookUrl;
  final int timeoutSeconds;
  final bool preferCloudBook;
  final bool useKnownMoves;
  final bool useEndgameBook;
  final bool useCandidateMoves;
  final int outOfBookPlyLimit;

  Map<String, dynamic> toJson() {
    return {
      'useCloudEngineOpeningBook': useCloudEngineOpeningBook,
      'useCloudBook': useCloudBook,
      'cloudBookUrl': cloudBookUrl,
      'timeoutSeconds': timeoutSeconds,
      'preferCloudBook': preferCloudBook,
      'useKnownMoves': useKnownMoves,
      'useEndgameBook': useEndgameBook,
      'useCandidateMoves': useCandidateMoves,
      'outOfBookPlyLimit': outOfBookPlyLimit,
    };
  }

  OpeningBookSettings copyWith({
    bool? useCloudEngineOpeningBook,
    bool? useCloudBook,
    String? cloudBookUrl,
    int? timeoutSeconds,
    bool? preferCloudBook,
    bool? useKnownMoves,
    bool? useEndgameBook,
    bool? useCandidateMoves,
    int? outOfBookPlyLimit,
  }) {
    return OpeningBookSettings(
      useCloudEngineOpeningBook:
          useCloudEngineOpeningBook ?? this.useCloudEngineOpeningBook,
      useCloudBook: useCloudBook ?? this.useCloudBook,
      cloudBookUrl: cloudBookUrl ?? this.cloudBookUrl,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
      preferCloudBook: preferCloudBook ?? this.preferCloudBook,
      useKnownMoves: useKnownMoves ?? this.useKnownMoves,
      useEndgameBook: useEndgameBook ?? this.useEndgameBook,
      useCandidateMoves: useCandidateMoves ?? this.useCandidateMoves,
      outOfBookPlyLimit: outOfBookPlyLimit ?? this.outOfBookPlyLimit,
    );
  }
}

bool _boolField(Map<String, dynamic> json, String key, bool fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected boolean field "$key"');
}

String _stringField(Map<String, dynamic> json, String key, String fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string field "$key"');
}

int _boundedIntField(
  Map<String, dynamic> json,
  String key,
  int fallback, {
  required int min,
  required int max,
}) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is int && value >= min && value <= max) {
    return value;
  }
  throw FormatException('Expected "$key" to be $min through $max');
}
