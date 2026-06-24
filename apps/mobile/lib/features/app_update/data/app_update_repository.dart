import 'dart:convert';
import 'dart:io';

import '../domain/app_release.dart';

class HttpAppUpdateRepository implements AppUpdateRepository {
  HttpAppUpdateRepository({
    required this.baseUri,
    HttpClient Function()? clientFactory,
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  final Uri baseUri;
  final HttpClient Function() _clientFactory;

  @override
  Future<AppRelease> loadLatestRelease({String platform = 'android'}) async {
    final body = await _getJson(
      '/api/app-release/latest?platform=${Uri.encodeQueryComponent(platform)}',
    );
    final release = body['release'];
    if (release is! Map<String, dynamic>) {
      throw const FormatException('Invalid app release response');
    }
    return _releaseFromJson(release);
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final client = _clientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(baseUri.resolve(path));
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final text = await utf8.decodeStream(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _exceptionFromErrorResponse(response.statusCode, text);
      }
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object');
      }
      if (decoded['ok'] == false) {
        throw AppUpdateHttpException.fromJson(decoded);
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }
}

Uri appReleaseBaseUriFromServerUrl(String serverUrl) {
  final uri = Uri.parse(serverUrl.trim());
  if (uri.scheme == 'ws' || uri.scheme == 'wss') {
    return uri.replace(
      scheme: uri.scheme == 'wss' ? 'https' : 'http',
      path: '',
      query: null,
      fragment: null,
    );
  }
  if (uri.scheme == 'http' || uri.scheme == 'https') {
    return uri.replace(path: '', query: null, fragment: null);
  }
  throw FormatException('Unsupported server URL scheme: ${uri.scheme}');
}

class AppUpdateHttpException implements Exception {
  const AppUpdateHttpException(this.code, this.message);

  factory AppUpdateHttpException.fromJson(Map<String, dynamic> json) {
    return AppUpdateHttpException(
      _stringOrDefault(json, 'code', 'unknown'),
      _stringOrDefault(json, 'message', 'Request failed'),
    );
  }

  final String code;
  final String message;

  @override
  String toString() => 'AppUpdateHttpException($code, $message)';
}

AppUpdateHttpException _exceptionFromErrorResponse(
  int statusCode,
  String text,
) {
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) {
      return AppUpdateHttpException.fromJson(decoded);
    }
  } on FormatException {
    // Fall through to a generic HTTP error below.
  }

  return AppUpdateHttpException('http_$statusCode', 'HTTP $statusCode');
}

AppRelease _releaseFromJson(Map<String, dynamic> json) {
  return AppRelease(
    platform: _requiredString(json, 'platform'),
    versionName: _requiredString(json, 'versionName'),
    versionCode: _requiredInt(json, 'versionCode'),
    apkUrl: Uri.parse(_requiredString(json, 'apkUrl')),
    apkSizeBytes: _requiredInt(json, 'apkSizeBytes'),
    sha256: _nullableString(json, 'sha256'),
    forceUpdate: _requiredBool(json, 'forceUpdate'),
    releaseNotes: _requiredStringList(json, 'releaseNotes'),
    publishedAt: DateTime.parse(_requiredString(json, 'publishedAt')),
  );
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw FormatException('Missing string field: $key');
}

String? _nullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Invalid nullable string field: $key');
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw FormatException('Missing int field: $key');
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('Missing bool field: $key');
}

List<String> _requiredStringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is List && value.every((item) => item is String)) {
    return value.cast<String>();
  }
  throw FormatException('Missing string list field: $key');
}

String _stringOrDefault(
  Map<String, dynamic> json,
  String key,
  String defaultValue,
) {
  final value = json[key];
  return value is String && value.isNotEmpty ? value : defaultValue;
}
