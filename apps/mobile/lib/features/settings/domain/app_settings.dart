import '../../board/domain/board_theme.dart';
import '../../engine_play/domain/engine_play_settings.dart';
import '../../opening_book/domain/opening_book_settings.dart';

const defaultOnlineServerUrl = 'ws://121.37.117.12/ws';
const defaultDebugServerUrl = 'ws://10.0.2.2:8787';
const _productBuild = bool.fromEnvironment('dart.vm.product');
const defaultServerUrl = _productBuild
    ? defaultOnlineServerUrl
    : defaultDebugServerUrl;
const defaultArrowColorValues = <int>[0xFF2E7D32, 0xFF1D4ED8];
const localEngineThreadOptions = <int>[2, 4, 6, 8];
const localEngineHashMbOptions = <int>[32, 64, 128, 256];
const localEngineMoveTimeSecondsOptions = <int>[5, 10, 0];
const localEngineMaxDepthOptions = <int>[16, 20, 24, 0];

enum AnalysisSource {
  online,
  local;

  bool get isOnline => this == AnalysisSource.online;
}

enum MoveHintDisplayMode { always, analysisOnly, never }

class AppSettings {
  const AppSettings({
    required this.serverUrl,
    required this.accessKey,
    required this.multipv,
    required this.engineThreads,
    required this.engineHashMb,
    this.analysisSource = AnalysisSource.online,
    this.localMoveTimeSeconds = 5,
    this.localMaxDepth = 16,
    this.localPonder = false,
    this.boardThemeId = defaultBoardThemeId,
    this.arrowColorValues = defaultArrowColorValues,
    this.soundEffectsEnabled = false,
    this.restoreLastPositionOnStartup = true,
    this.moveHintDisplayMode = MoveHintDisplayMode.always,
    this.hideScore = false,
    this.hideThinkingDetails = false,
    this.maxThinkingMoveCount = 8,
    this.enginePlaySettings = const EnginePlaySettings.defaults(),
    this.openingBookSettings = const OpeningBookSettings.defaults(),
  });

  const AppSettings.defaults()
    : serverUrl = defaultServerUrl,
      accessKey = '',
      multipv = 3,
      engineThreads = 4,
      engineHashMb = 64,
      analysisSource = AnalysisSource.online,
      localMoveTimeSeconds = 5,
      localMaxDepth = 16,
      localPonder = false,
      boardThemeId = defaultBoardThemeId,
      arrowColorValues = defaultArrowColorValues,
      soundEffectsEnabled = false,
      restoreLastPositionOnStartup = true,
      moveHintDisplayMode = MoveHintDisplayMode.always,
      hideScore = false,
      hideThinkingDetails = false,
      maxThinkingMoveCount = 8,
      enginePlaySettings = const EnginePlaySettings.defaults(),
      openingBookSettings = const OpeningBookSettings.defaults();

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings.defaults();
    return AppSettings(
      serverUrl: normalizeServerUrl(
        _stringField(json, 'serverUrl', defaults.serverUrl),
      ),
      accessKey: _stringField(json, 'accessKey', defaults.accessKey),
      multipv: _multipvField(json, 'multipv', defaults.multipv),
      engineThreads: _localEngineOptionField(
        json,
        'engineThreads',
        defaults.engineThreads,
        localEngineThreadOptions,
      ),
      engineHashMb: _localEngineOptionField(
        json,
        'engineHashMb',
        defaults.engineHashMb,
        localEngineHashMbOptions,
      ),
      analysisSource: _analysisSourceField(
        json,
        'analysisSource',
        defaults.analysisSource,
      ),
      localMoveTimeSeconds: _localEngineOptionField(
        json,
        'localMoveTimeSeconds',
        defaults.localMoveTimeSeconds,
        localEngineMoveTimeSecondsOptions,
      ),
      localMaxDepth: _localEngineOptionField(
        json,
        'localMaxDepth',
        defaults.localMaxDepth,
        localEngineMaxDepthOptions,
      ),
      localPonder: _boolField(json, 'localPonder', defaults.localPonder),
      boardThemeId: normalizeBoardThemeId(
        _nullableStringField(json, 'boardThemeId'),
      ),
      arrowColorValues: _arrowColorValuesField(
        json,
        'arrowColorValues',
        defaults.arrowColorValues,
      ),
      soundEffectsEnabled: _boolField(
        json,
        'soundEffectsEnabled',
        defaults.soundEffectsEnabled,
      ),
      restoreLastPositionOnStartup: _boolField(
        json,
        'restoreLastPositionOnStartup',
        defaults.restoreLastPositionOnStartup,
      ),
      moveHintDisplayMode: _moveHintDisplayModeField(
        json,
        'moveHintDisplayMode',
        defaults.moveHintDisplayMode,
      ),
      hideScore: _boolField(json, 'hideScore', defaults.hideScore),
      hideThinkingDetails: _boolField(
        json,
        'hideThinkingDetails',
        defaults.hideThinkingDetails,
      ),
      maxThinkingMoveCount: _boundedIntegerField(
        json,
        'maxThinkingMoveCount',
        defaults.maxThinkingMoveCount,
        min: 1,
        max: 16,
      ),
      enginePlaySettings: _enginePlaySettingsField(
        json,
        'enginePlaySettings',
        defaults.enginePlaySettings,
      ),
      openingBookSettings: _openingBookSettingsField(
        json,
        'openingBookSettings',
        defaults.openingBookSettings,
      ),
    );
  }

  final String serverUrl;
  final String accessKey;
  final int multipv;
  final int engineThreads;
  final int engineHashMb;
  final AnalysisSource analysisSource;
  final int localMoveTimeSeconds;
  final int localMaxDepth;
  final bool localPonder;
  final String boardThemeId;
  final List<int> arrowColorValues;
  final bool soundEffectsEnabled;
  final bool restoreLastPositionOnStartup;
  final MoveHintDisplayMode moveHintDisplayMode;
  final bool hideScore;
  final bool hideThinkingDetails;
  final int maxThinkingMoveCount;
  final EnginePlaySettings enginePlaySettings;
  final OpeningBookSettings openingBookSettings;

  int get ownArrowColorValue => arrowColorValueForRank(1);

  int get opponentArrowColorValue => arrowColorValueForRank(2);

  int arrowColorValueForRank(int rank) {
    final index = rank <= 1 ? 0 : 1;
    if (index < 0 || index >= arrowColorValues.length) {
      return defaultArrowColorValues.first;
    }
    return _opaqueColorValue(arrowColorValues[index]);
  }

  AppSettings copyWith({
    String? serverUrl,
    String? accessKey,
    int? multipv,
    int? engineThreads,
    int? engineHashMb,
    AnalysisSource? analysisSource,
    int? localMoveTimeSeconds,
    int? localMaxDepth,
    bool? localPonder,
    String? boardThemeId,
    List<int>? arrowColorValues,
    bool? soundEffectsEnabled,
    bool? restoreLastPositionOnStartup,
    MoveHintDisplayMode? moveHintDisplayMode,
    bool? hideScore,
    bool? hideThinkingDetails,
    int? maxThinkingMoveCount,
    EnginePlaySettings? enginePlaySettings,
    OpeningBookSettings? openingBookSettings,
  }) {
    return AppSettings(
      serverUrl: serverUrl ?? this.serverUrl,
      accessKey: accessKey ?? this.accessKey,
      multipv: multipv ?? this.multipv,
      engineThreads: engineThreads ?? this.engineThreads,
      engineHashMb: engineHashMb ?? this.engineHashMb,
      analysisSource: analysisSource ?? this.analysisSource,
      localMoveTimeSeconds: localMoveTimeSeconds ?? this.localMoveTimeSeconds,
      localMaxDepth: localMaxDepth ?? this.localMaxDepth,
      localPonder: localPonder ?? this.localPonder,
      boardThemeId: boardThemeId ?? this.boardThemeId,
      arrowColorValues: arrowColorValues ?? this.arrowColorValues,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      restoreLastPositionOnStartup:
          restoreLastPositionOnStartup ?? this.restoreLastPositionOnStartup,
      moveHintDisplayMode: moveHintDisplayMode ?? this.moveHintDisplayMode,
      hideScore: hideScore ?? this.hideScore,
      hideThinkingDetails: hideThinkingDetails ?? this.hideThinkingDetails,
      maxThinkingMoveCount: maxThinkingMoveCount ?? this.maxThinkingMoveCount,
      enginePlaySettings: enginePlaySettings ?? this.enginePlaySettings,
      openingBookSettings: openingBookSettings ?? this.openingBookSettings,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'serverUrl': serverUrl,
      'accessKey': accessKey,
      'multipv': multipv,
      'engineThreads': engineThreads,
      'engineHashMb': engineHashMb,
      'analysisSource': analysisSource.name,
      'localMoveTimeSeconds': localMoveTimeSeconds,
      'localMaxDepth': localMaxDepth,
      'localPonder': localPonder,
      'boardThemeId': boardThemeId,
      'arrowColorValues': arrowColorValues,
      'soundEffectsEnabled': soundEffectsEnabled,
      'restoreLastPositionOnStartup': restoreLastPositionOnStartup,
      'moveHintDisplayMode': moveHintDisplayMode.name,
      'hideScore': hideScore,
      'hideThinkingDetails': hideThinkingDetails,
      'maxThinkingMoveCount': maxThinkingMoveCount,
      'enginePlaySettings': enginePlaySettings.toJson(),
      'openingBookSettings': openingBookSettings.toJson(),
    };
  }
}

String normalizeServerUrl(
  String serverUrl, {
  bool productBuild = _productBuild,
}) {
  final trimmed = serverUrl.trim();
  if (productBuild && trimmed == defaultDebugServerUrl) {
    return defaultOnlineServerUrl;
  }
  return trimmed;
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

String? _nullableStringField(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string field "$key"');
}

int _multipvField(Map<String, dynamic> json, String key, int fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is! int) {
    throw FormatException('Expected integer field "$key"');
  }
  if (value >= 1 && value <= 6) {
    return value;
  }
  throw FormatException('Expected "$key" to be 1 through 6');
}

int _boundedIntegerField(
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
  if (value is! int) {
    throw FormatException('Expected integer field "$key"');
  }
  if (value >= min && value <= max) {
    return value;
  }
  throw FormatException('Expected "$key" to be $min through $max');
}

int _localEngineOptionField(
  Map<String, dynamic> json,
  String key,
  int fallback,
  List<int> allowedValues,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is! int) {
    throw FormatException('Expected integer field "$key"');
  }
  if (value < 0) {
    throw FormatException('Expected "$key" to be non-negative');
  }
  if (allowedValues.contains(value)) {
    return value;
  }
  return allowedValues.first;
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

AnalysisSource _analysisSourceField(
  Map<String, dynamic> json,
  String key,
  AnalysisSource fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is String) {
    for (final source in AnalysisSource.values) {
      if (source.name == value) {
        return source;
      }
    }
  }
  throw FormatException('Expected valid analysis source in "$key"');
}

MoveHintDisplayMode _moveHintDisplayModeField(
  Map<String, dynamic> json,
  String key,
  MoveHintDisplayMode fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is String) {
    for (final mode in MoveHintDisplayMode.values) {
      if (mode.name == value) {
        return mode;
      }
    }
  }
  throw FormatException('Expected valid move hint display mode in "$key"');
}

List<int> _arrowColorValuesField(
  Map<String, dynamic> json,
  String key,
  List<int> fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is! List || value.length < 2) {
    throw FormatException(
      'Expected at least two integer color values in "$key"',
    );
  }
  return [
    for (final item in value.take(2))
      if (item is int)
        _opaqueColorValue(item)
      else
        throw FormatException('Expected integer color in "$key"'),
  ];
}

int _opaqueColorValue(int value) {
  return 0xFF000000 | (value & 0x00FFFFFF);
}

EnginePlaySettings _enginePlaySettingsField(
  Map<String, dynamic> json,
  String key,
  EnginePlaySettings fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is Map<String, dynamic>) {
    return EnginePlaySettings.fromJson(value);
  }
  throw FormatException('Expected object field "$key"');
}

OpeningBookSettings _openingBookSettingsField(
  Map<String, dynamic> json,
  String key,
  OpeningBookSettings fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is Map<String, dynamic>) {
    return OpeningBookSettings.fromJson(value);
  }
  throw FormatException('Expected object field "$key"');
}
