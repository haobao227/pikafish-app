import '../../engine_play/domain/engine_play_settings.dart';

class AppSettings {
  const AppSettings({
    required this.serverUrl,
    required this.accessKey,
    required this.multipv,
    required this.engineThreads,
    required this.engineHashMb,
    this.enginePlaySettings = const EnginePlaySettings.defaults(),
  });

  const AppSettings.defaults()
    : serverUrl = 'ws://10.0.2.2:8787',
      accessKey = '',
      multipv = 3,
      engineThreads = 1,
      engineHashMb = 64,
      enginePlaySettings = const EnginePlaySettings.defaults();

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings.defaults();
    return AppSettings(
      serverUrl: _stringField(json, 'serverUrl', defaults.serverUrl),
      accessKey: _stringField(json, 'accessKey', defaults.accessKey),
      multipv: _multipvField(json, 'multipv', defaults.multipv),
      engineThreads: _positiveIntegerField(
        json,
        'engineThreads',
        defaults.engineThreads,
      ),
      engineHashMb: _positiveIntegerField(
        json,
        'engineHashMb',
        defaults.engineHashMb,
      ),
      enginePlaySettings: _enginePlaySettingsField(
        json,
        'enginePlaySettings',
        defaults.enginePlaySettings,
      ),
    );
  }

  final String serverUrl;
  final String accessKey;
  final int multipv;
  final int engineThreads;
  final int engineHashMb;
  final EnginePlaySettings enginePlaySettings;

  AppSettings copyWith({
    String? serverUrl,
    String? accessKey,
    int? multipv,
    int? engineThreads,
    int? engineHashMb,
    EnginePlaySettings? enginePlaySettings,
  }) {
    return AppSettings(
      serverUrl: serverUrl ?? this.serverUrl,
      accessKey: accessKey ?? this.accessKey,
      multipv: multipv ?? this.multipv,
      engineThreads: engineThreads ?? this.engineThreads,
      engineHashMb: engineHashMb ?? this.engineHashMb,
      enginePlaySettings: enginePlaySettings ?? this.enginePlaySettings,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'serverUrl': serverUrl,
      'accessKey': accessKey,
      'multipv': multipv,
      'engineThreads': engineThreads,
      'engineHashMb': engineHashMb,
      'enginePlaySettings': enginePlaySettings.toJson(),
    };
  }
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

int _multipvField(Map<String, dynamic> json, String key, int fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is! int) {
    throw FormatException('Expected integer field "$key"');
  }
  if (value == 1 || value == 2 || value == 3) {
    return value;
  }
  throw FormatException('Expected "$key" to be 1, 2, or 3');
}

int _positiveIntegerField(Map<String, dynamic> json, String key, int fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is! int) {
    throw FormatException('Expected integer field "$key"');
  }
  if (value > 0) {
    return value;
  }
  throw FormatException('Expected "$key" to be positive');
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
