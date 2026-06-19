import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/features/diagnostics/domain/connection_diagnostics.dart';

void main() {
  group('ConnectionDiagnosticsRunner', () {
    test(
      'checks health, authenticated status, and websocket handshake',
      () async {
        final requestedUris = <Uri>[];
        final runner = ConnectionDiagnosticsRunner(
          httpGet: (uri, {headers = const {}}) async {
            requestedUris.add(uri);
            if (uri.path == '/healthz') {
              return const DiagnosticHttpResponse(
                statusCode: 200,
                body: {'ok': true, 'status': 'ok'},
              );
            }
            expect(headers, {'x-access-key': 'secret', 'x-user-key': 'secret'});
            if (uri.path == '/api/me') {
              return const DiagnosticHttpResponse(
                statusCode: 200,
                body: {
                  'ok': true,
                  'identity': {'label': '测试 Key'},
                },
              );
            }
            return const DiagnosticHttpResponse(
              statusCode: 200,
              body: {
                'ok': true,
                'status': 'ok',
                'serverTimeMs': 2500,
                'uptimeMs': 1500,
                'connections': {
                  'active': 1,
                  'authorized': 1,
                  'totalAccepted': 4,
                },
                'engine': {'active': 1, 'max': 2, 'queued': 0, 'rejected': 0},
              },
            );
          },
          socketCheck: (uri, {required accessKey}) async {
            expect(uri, Uri.parse('ws://example.com:8787'));
            expect(accessKey, 'secret');
            return const DiagnosticSocketResult(
              ok: true,
              message: 'WebSocket hello ok',
            );
          },
        );

        final report = await runner.run(
          serverUrl: 'ws://example.com:8787',
          accessKey: 'secret',
        );

        expect(report.summary, DiagnosticLevel.ok);
        expect(requestedUris, [
          Uri.parse('http://example.com:8787/healthz'),
          Uri.parse('http://example.com:8787/status'),
          Uri.parse('http://example.com:8787/api/me'),
        ]);
        expect(
          report.steps.map((step) => step.level),
          everyElement(DiagnosticLevel.ok),
        );
        expect(report.status?.engineMax, 2);
        expect(report.status?.engineQueued, 0);
      },
    );

    test('fails early for invalid server urls', () async {
      final runner = ConnectionDiagnosticsRunner(
        httpGet: (_, {headers = const {}}) {
          throw StateError('http should not be called');
        },
        socketCheck: (_, {required accessKey}) {
          throw StateError('websocket should not be called');
        },
      );

      final report = await runner.run(
        serverUrl: 'http://bad',
        accessKey: 'secret',
      );

      expect(report.summary, DiagnosticLevel.fail);
      expect(report.steps.single.message, contains('ws://'));
    });

    test('reports websocket analysis errors with code', () async {
      final runner = ConnectionDiagnosticsRunner(
        httpGet: (_, {headers = const {}}) async =>
            const DiagnosticHttpResponse(statusCode: 200, body: {'ok': true}),
        socketCheck: (_, {required accessKey}) async =>
            const DiagnosticSocketResult(
              ok: false,
              message: 'Unauthorized websocket client',
              error: AnalysisError(
                code: 'AUTH_REQUIRED',
                message: 'Unauthorized websocket client',
                retryable: false,
              ),
            ),
      );

      final report = await runner.run(
        serverUrl: 'ws://127.0.0.1:8787',
        accessKey: 'wrong',
      );

      expect(report.summary, DiagnosticLevel.fail);
      expect(report.steps.last.title, 'WebSocket');
      expect(report.steps.last.message, contains('AUTH_REQUIRED'));
    });
  });
}
