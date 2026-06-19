import 'dart:convert';
import 'dart:io';

import '../domain/game_record.dart';
import '../domain/online_record.dart';
import 'online_record_repository.dart';
import 'pfc_codec.dart';

class HttpOnlineRecordRepository implements OnlineRecordRepository {
  HttpOnlineRecordRepository({
    required this.baseUri,
    required this.accessKey,
    HttpClient Function()? clientFactory,
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  final Uri baseUri;
  final String accessKey;
  final HttpClient Function() _clientFactory;
  final Map<String, OnlineRecordSummary> _summariesById = {};

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    final body = await _getJson('/api/records/categories');
    final categories = body['categories'];
    if (categories is! List) {
      throw const FormatException('Invalid categories response');
    }

    return categories
        .map((item) => _categoryFromJson(_asMap(item)))
        .toList(growable: false);
  }

  @override
  Future<List<OnlineRecordSummary>> loadRecords(String categoryId) async {
    final body = await _getJson(
      '/api/records/categories/${Uri.encodeComponent(categoryId)}/records',
    );
    final records = body['records'];
    if (records is! List) {
      throw const FormatException('Invalid records response');
    }

    final summaries = records
        .map((item) => _summaryFromJson(_asMap(item)))
        .toList(growable: false);
    for (final summary in summaries) {
      _summariesById[summary.id] = summary;
    }
    return summaries;
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) async {
    final text = await _getText(
      '/api/records/records/${Uri.encodeComponent(recordId)}/download',
    );
    final record = PfcCodec.decode(text);
    final summary = _summariesById[recordId];
    return record.copyWith(
      source: record.source ?? 'subscription',
      remoteRecordId: record.remoteRecordId ?? summary?.id ?? recordId,
      remoteCategoryId: record.remoteCategoryId ?? summary?.categoryId,
      remoteVersion: record.remoteVersion ?? summary?.version,
      remoteChecksum: record.remoteChecksum ?? summary?.checksum,
      downloadedAt: record.downloadedAt ?? DateTime.now(),
    );
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final text = await _getText(path);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected JSON object');
    }
    if (decoded['ok'] == false) {
      throw OnlineRecordHttpException.fromJson(decoded);
    }
    return decoded;
  }

  Future<String> _getText(String path) async {
    final client = _clientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(baseUri.resolve(path));
      final trimmedAccessKey = accessKey.trim();
      if (trimmedAccessKey.isNotEmpty) {
        request.headers.set('x-access-key', trimmedAccessKey);
        request.headers.set('x-user-key', trimmedAccessKey);
      }

      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final text = await utf8.decodeStream(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _exceptionFromErrorResponse(response.statusCode, text);
      }
      return text;
    } finally {
      client.close(force: true);
    }
  }
}

Uri onlineRecordBaseUriFromServerUrl(String serverUrl) {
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

class OnlineRecordHttpException implements Exception {
  const OnlineRecordHttpException(this.code, this.message);

  factory OnlineRecordHttpException.fromJson(Map<String, dynamic> json) {
    return OnlineRecordHttpException(
      _stringOrDefault(json, 'code', 'unknown'),
      _stringOrDefault(json, 'message', 'Request failed'),
    );
  }

  final String code;
  final String message;

  @override
  String toString() => 'OnlineRecordHttpException($code, $message)';
}

OnlineRecordHttpException _exceptionFromErrorResponse(
  int statusCode,
  String text,
) {
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) {
      return OnlineRecordHttpException.fromJson(decoded);
    }
  } on FormatException {
    // Fall through to a generic HTTP error below.
  }

  return OnlineRecordHttpException('http_$statusCode', 'HTTP $statusCode');
}

OnlineRecordCategory _categoryFromJson(Map<String, dynamic> json) {
  return OnlineRecordCategory(
    id: _requiredString(json, 'id'),
    title: _requiredString(json, 'title'),
    sortOrder: _requiredInt(json, 'sortOrder'),
    recordCount: _requiredInt(json, 'recordCount'),
    accessTier: _requiredString(json, 'accessTier'),
    entitlementKey: _nullableString(json, 'entitlementKey'),
    locked: _requiredBool(json, 'locked'),
    updatedAt: _requiredDateTime(json, 'updatedAt'),
  );
}

OnlineRecordSummary _summaryFromJson(Map<String, dynamic> json) {
  return OnlineRecordSummary(
    id: _requiredString(json, 'id'),
    categoryId: _requiredString(json, 'categoryId'),
    title: _requiredString(json, 'title'),
    fileName: _requiredString(json, 'fileName'),
    version: _requiredInt(json, 'version'),
    checksum: _requiredString(json, 'checksum'),
    sizeBytes: _requiredInt(json, 'sizeBytes'),
    accessTier: _requiredString(json, 'accessTier'),
    entitlementKey: _nullableString(json, 'entitlementKey'),
    locked: _requiredBool(json, 'locked'),
    updatedAt: _requiredDateTime(json, 'updatedAt'),
  );
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw const FormatException('Expected JSON object');
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string field "$key"');
}

String _stringOrDefault(
  Map<String, dynamic> json,
  String key,
  String defaultValue,
) {
  final value = json[key];
  if (value == null) {
    return defaultValue;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected string field "$key"');
}

String? _nullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null || value is String) {
    return value;
  }
  throw FormatException('Expected nullable string field "$key"');
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw FormatException('Expected int field "$key"');
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected bool field "$key"');
}

DateTime _requiredDateTime(Map<String, dynamic> json, String key) {
  return DateTime.parse(_requiredString(json, key));
}
