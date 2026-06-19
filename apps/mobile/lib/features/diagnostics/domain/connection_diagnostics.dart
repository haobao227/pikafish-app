import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../core/protocol/messages.dart';
import '../../../core/protocol/ws_client.dart';

typedef DiagnosticHttpGet =
    Future<DiagnosticHttpResponse> Function(
      Uri uri, {
      Map<String, String> headers,
    });

typedef DiagnosticSocketCheck =
    Future<DiagnosticSocketResult> Function(
      Uri uri, {
      required String accessKey,
    });

enum DiagnosticLevel { ok, warning, fail }

class DiagnosticHttpResponse {
  const DiagnosticHttpResponse({required this.statusCode, required this.body});

  final int statusCode;
  final Map<String, dynamic> body;
}

class DiagnosticSocketResult {
  const DiagnosticSocketResult({
    required this.ok,
    required this.message,
    this.error,
  });

  final bool ok;
  final String message;
  final AnalysisError? error;
}

class ConnectionDiagnosticStep {
  const ConnectionDiagnosticStep({
    required this.title,
    required this.level,
    required this.message,
  });

  final String title;
  final DiagnosticLevel level;
  final String message;
}

class ConnectionStatusSnapshot {
  const ConnectionStatusSnapshot({
    required this.activeConnections,
    required this.authorizedConnections,
    required this.engineActive,
    required this.engineMax,
    required this.engineQueued,
    required this.engineRejected,
    required this.uptimeMs,
  });

  factory ConnectionStatusSnapshot.fromJson(Map<String, dynamic> json) {
    final connections = _objectField(json, 'connections');
    final engine = _objectField(json, 'engine');
    return ConnectionStatusSnapshot(
      activeConnections: _intField(connections, 'active'),
      authorizedConnections: _intField(connections, 'authorized'),
      engineActive: _intField(engine, 'active'),
      engineMax: _intField(engine, 'max'),
      engineQueued: _intField(engine, 'queued'),
      engineRejected: _intField(engine, 'rejected'),
      uptimeMs: _intField(json, 'uptimeMs'),
    );
  }

  final int activeConnections;
  final int authorizedConnections;
  final int engineActive;
  final int engineMax;
  final int engineQueued;
  final int engineRejected;
  final int uptimeMs;
}

class ConnectionDiagnosticReport {
  const ConnectionDiagnosticReport({
    required this.summary,
    required this.steps,
    this.status,
  });

  final DiagnosticLevel summary;
  final List<ConnectionDiagnosticStep> steps;
  final ConnectionStatusSnapshot? status;
}

class ConnectionDiagnosticsRunner {
  const ConnectionDiagnosticsRunner({
    DiagnosticHttpGet? httpGet,
    DiagnosticSocketCheck? socketCheck,
    Duration timeout = const Duration(seconds: 5),
  }) : _httpGet = httpGet,
       _socketCheck = socketCheck,
       _timeout = timeout;

  final DiagnosticHttpGet? _httpGet;
  final DiagnosticSocketCheck? _socketCheck;
  final Duration _timeout;

  Future<ConnectionDiagnosticReport> run({
    required String serverUrl,
    required String accessKey,
  }) async {
    final wsUri = Uri.tryParse(serverUrl.trim());
    if (wsUri == null ||
        wsUri.host.isEmpty ||
        (wsUri.scheme != 'ws' && wsUri.scheme != 'wss')) {
      return const ConnectionDiagnosticReport(
        summary: DiagnosticLevel.fail,
        steps: [
          ConnectionDiagnosticStep(
            title: '服务器地址',
            level: DiagnosticLevel.fail,
            message: '服务器地址必须是 ws:// 或 wss:// 开头的 WebSocket 地址',
          ),
        ],
      );
    }

    if (accessKey.trim().isEmpty) {
      return const ConnectionDiagnosticReport(
        summary: DiagnosticLevel.fail,
        steps: [
          ConnectionDiagnosticStep(
            title: 'Access Key',
            level: DiagnosticLevel.fail,
            message: 'Access Key 不能为空',
          ),
        ],
      );
    }

    final steps = <ConnectionDiagnosticStep>[];
    ConnectionStatusSnapshot? status;

    steps.add(await _checkHealth(wsUri));
    final statusResult = await _checkStatus(wsUri, accessKey.trim());
    steps.add(statusResult.step);
    status = statusResult.status;
    steps.add(await _checkUserKey(wsUri, accessKey.trim()));
    steps.add(await _checkSocket(wsUri, accessKey.trim()));

    return ConnectionDiagnosticReport(
      summary: _summaryFor(steps),
      steps: List.unmodifiable(steps),
      status: status,
    );
  }

  Future<ConnectionDiagnosticStep> _checkHealth(Uri wsUri) async {
    try {
      final response = await _get(_httpUri(wsUri, '/healthz'));
      if (response.statusCode == 200 && response.body['ok'] == true) {
        return const ConnectionDiagnosticStep(
          title: 'HTTP 健康检查',
          level: DiagnosticLevel.ok,
          message: '服务器 /healthz 正常',
        );
      }
      return ConnectionDiagnosticStep(
        title: 'HTTP 健康检查',
        level: DiagnosticLevel.fail,
        message: '服务器返回 ${response.statusCode}',
      );
    } on Object catch (error) {
      return ConnectionDiagnosticStep(
        title: 'HTTP 健康检查',
        level: DiagnosticLevel.fail,
        message: error.toString(),
      );
    }
  }

  Future<({ConnectionDiagnosticStep step, ConnectionStatusSnapshot? status})>
  _checkStatus(Uri wsUri, String accessKey) async {
    try {
      final response = await _get(
        _httpUri(wsUri, '/status'),
        headers: {'x-access-key': accessKey, 'x-user-key': accessKey},
      );
      if (response.statusCode == 401) {
        return const (
          step: ConnectionDiagnosticStep(
            title: '状态接口',
            level: DiagnosticLevel.fail,
            message: 'Access Key 验证失败',
          ),
          status: null,
        );
      }
      if (response.statusCode != 200 || response.body['ok'] != true) {
        return (
          step: ConnectionDiagnosticStep(
            title: '状态接口',
            level: DiagnosticLevel.fail,
            message: '服务器返回 ${response.statusCode}',
          ),
          status: null,
        );
      }

      final status = ConnectionStatusSnapshot.fromJson(response.body);
      return (
        step: ConnectionDiagnosticStep(
          title: '状态接口',
          level: DiagnosticLevel.ok,
          message:
              '连接 ${status.activeConnections}/${status.authorizedConnections}，'
              '引擎 ${status.engineActive}/${status.engineMax}，'
              '排队 ${status.engineQueued}',
        ),
        status: status,
      );
    } on Object catch (error) {
      return (
        step: ConnectionDiagnosticStep(
          title: '状态接口',
          level: DiagnosticLevel.fail,
          message: error.toString(),
        ),
        status: null,
      );
    }
  }

  Future<ConnectionDiagnosticStep> _checkUserKey(Uri wsUri, String accessKey) async {
    try {
      final response = await _get(
        _httpUri(wsUri, '/api/me'),
        headers: {'x-access-key': accessKey, 'x-user-key': accessKey},
      );
      if (response.statusCode == 200 && response.body['ok'] == true) {
        final identity = response.body['identity'];
        final label = identity is Map<String, dynamic> && identity['label'] is String
            ? identity['label'] as String
            : '用户 Key';
        return ConnectionDiagnosticStep(
          title: '用户 Key',
          level: DiagnosticLevel.ok,
          message: '$label 验证通过',
        );
      }
      return ConnectionDiagnosticStep(
        title: '用户 Key',
        level: DiagnosticLevel.fail,
        message: response.body['message'] is String
            ? response.body['message'] as String
            : '用户 Key 验证失败',
      );
    } on Object catch (error) {
      return ConnectionDiagnosticStep(
        title: '用户 Key',
        level: DiagnosticLevel.fail,
        message: error.toString(),
      );
    }
  }

  Future<ConnectionDiagnosticStep> _checkSocket(
    Uri wsUri,
    String accessKey,
  ) async {
    try {
      final result = _socketCheck == null
          ? await _realSocketCheck(wsUri, accessKey: accessKey)
          : await _socketCheck(wsUri, accessKey: accessKey).timeout(_timeout);
      if (result.ok) {
        return ConnectionDiagnosticStep(
          title: 'WebSocket',
          level: DiagnosticLevel.ok,
          message: result.message,
        );
      }
      final code = result.error?.code;
      return ConnectionDiagnosticStep(
        title: 'WebSocket',
        level: DiagnosticLevel.fail,
        message: code == null ? result.message : '$code：${result.message}',
      );
    } on Object catch (error) {
      return ConnectionDiagnosticStep(
        title: 'WebSocket',
        level: DiagnosticLevel.fail,
        message: error.toString(),
      );
    }
  }

  Future<DiagnosticHttpResponse> _get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) {
    final httpGet = _httpGet;
    if (httpGet != null) {
      return httpGet(uri, headers: headers).timeout(_timeout);
    }
    return _realHttpGet(uri, headers: headers);
  }

  Future<DiagnosticHttpResponse> _realHttpGet(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(uri).timeout(_timeout);
      for (final entry in headers.entries) {
        request.headers.set(entry.key, entry.value);
      }
      final response = await request.close().timeout(_timeout);
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout);
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object response');
      }
      return DiagnosticHttpResponse(
        statusCode: response.statusCode,
        body: decoded,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<DiagnosticSocketResult> _realSocketCheck(
    Uri uri, {
    required String accessKey,
  }) async {
    final client = AnalysisWsClient();
    final firstMessage = client.messages.first.timeout(_timeout);
    try {
      await client.connect(uri, accessKey: accessKey).timeout(_timeout);
      final message = await firstMessage;
      if (message case AnalysisStateMessage()) {
        return const DiagnosticSocketResult(
          ok: true,
          message: 'WebSocket hello ok',
        );
      }
      if (message case final AnalysisError error) {
        return DiagnosticSocketResult(
          ok: false,
          message: error.message,
          error: error,
        );
      }
      return DiagnosticSocketResult(
        ok: false,
        message: 'Unexpected server message: ${message.runtimeType}',
      );
    } on Object catch (error) {
      return DiagnosticSocketResult(ok: false, message: error.toString());
    } finally {
      await client.close();
    }
  }

  Uri _httpUri(Uri wsUri, String path) {
    return Uri(
      scheme: wsUri.scheme == 'wss' ? 'https' : 'http',
      userInfo: wsUri.userInfo,
      host: wsUri.host,
      port: wsUri.hasPort ? wsUri.port : null,
      path: path,
    );
  }

  DiagnosticLevel _summaryFor(List<ConnectionDiagnosticStep> steps) {
    if (steps.any((step) => step.level == DiagnosticLevel.fail)) {
      return DiagnosticLevel.fail;
    }
    if (steps.any((step) => step.level == DiagnosticLevel.warning)) {
      return DiagnosticLevel.warning;
    }
    return DiagnosticLevel.ok;
  }
}

Map<String, dynamic> _objectField(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw FormatException('Expected object field "$key"');
}

int _intField(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw FormatException('Expected integer field "$key"');
}
