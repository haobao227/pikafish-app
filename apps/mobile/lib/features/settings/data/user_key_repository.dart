import 'dart:convert';
import 'dart:io';

class UserKeyCheckResult {
  const UserKeyCheckResult({
    required this.ok,
    required this.message,
    this.label,
    this.entitlements = const [],
  });

  final bool ok;
  final String message;
  final String? label;
  final List<String> entitlements;
}

class UserKeyRepository {
  UserKeyRepository({HttpClient Function()? clientFactory})
    : _clientFactory = clientFactory ?? HttpClient.new;

  final HttpClient Function() _clientFactory;

  Future<UserKeyCheckResult> check({
    required String serverUrl,
    required String userKey,
  }) async {
    final trimmedKey = userKey.trim();
    if (trimmedKey.isEmpty) {
      return const UserKeyCheckResult(ok: false, message: '用户 Key 不能为空');
    }

    final uri = _httpBaseUri(serverUrl).resolve('/api/me');
    final client = _clientFactory()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(uri);
      request.headers.set('x-access-key', trimmedKey);
      request.headers.set('x-user-key', trimmedKey);
      final response = await request.close().timeout(const Duration(seconds: 10));
      final text = await utf8.decodeStream(response);
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object');
      }

      if (response.statusCode == 200 && decoded['ok'] == true) {
        final identity = decoded['identity'];
        if (identity is! Map<String, dynamic>) {
          throw const FormatException('Expected identity object');
        }
        return UserKeyCheckResult(
          ok: true,
          message: '用户 Key 可用',
          label: identity['label'] is String ? identity['label'] as String : null,
          entitlements: _stringList(identity['entitlements']),
        );
      }

      return UserKeyCheckResult(
        ok: false,
        message: decoded['message'] is String ? decoded['message'] as String : '用户 Key 校验失败',
      );
    } finally {
      client.close(force: true);
    }
  }
}

Uri _httpBaseUri(String serverUrl) {
  final uri = Uri.parse(serverUrl.trim());
  final scheme = switch (uri.scheme) {
    'ws' => 'http',
    'wss' => 'https',
    'http' => 'http',
    'https' => 'https',
    _ => throw FormatException('Unsupported server URL scheme: ${uri.scheme}'),
  };
  return Uri(
    scheme: scheme,
    userInfo: uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
  );
}

List<String> _stringList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value.whereType<String>().toList(growable: false);
}
