class AppSettings {
  const AppSettings({
    required this.serverUrl,
    required this.accessKey,
    required this.multipv,
  });

  const AppSettings.defaults()
    : serverUrl = 'ws://localhost:8787',
      accessKey = '',
      multipv = 3;

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings.defaults();
    return AppSettings(
      serverUrl: _stringField(json, 'serverUrl', defaults.serverUrl),
      accessKey: _stringField(json, 'accessKey', defaults.accessKey),
      multipv: _multipvField(json, 'multipv', defaults.multipv),
    );
  }

  final String serverUrl;
  final String accessKey;
  final int multipv;

  AppSettings copyWith({String? serverUrl, String? accessKey, int? multipv}) {
    return AppSettings(
      serverUrl: serverUrl ?? this.serverUrl,
      accessKey: accessKey ?? this.accessKey,
      multipv: multipv ?? this.multipv,
    );
  }

  Map<String, dynamic> toJson() {
    return {'serverUrl': serverUrl, 'accessKey': accessKey, 'multipv': multipv};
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
