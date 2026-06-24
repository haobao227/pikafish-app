import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/app_update/data/app_update_repository.dart';

void main() {
  late HttpServer server;
  late Uri baseUri;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    server.listen((request) {
      switch (request.uri.path) {
        case '/api/app-release/latest':
          if (request.uri.queryParameters['platform'] != 'android') {
            _writeJson(request.response, 404, {
              'ok': false,
              'code': 'not_found',
              'message': 'Not found',
            });
            return;
          }
          _writeJson(request.response, 200, {
            'ok': true,
            'release': {
              'platform': 'android',
              'versionName': '0.1.1',
              'versionCode': 2,
              'apkUrl': 'https://download.example.test/pikafish-0.1.1.apk',
              'apkSizeBytes': 35000000,
              'sha256':
                  '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
              'forceUpdate': false,
              'releaseNotes': ['新增检查更新', '优化发布流程'],
              'publishedAt': '2026-06-24T12:00:00.000+08:00',
            },
          });
        default:
          _writeJson(request.response, 404, {
            'ok': false,
            'code': 'not_found',
            'message': 'Not found',
          });
      }
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  test('maps websocket server URL to app release HTTP base URL', () {
    expect(
      appReleaseBaseUriFromServerUrl('ws://10.0.2.2:8787').toString(),
      'http://10.0.2.2:8787',
    );
    expect(
      appReleaseBaseUriFromServerUrl('wss://api.example.com/ws').toString(),
      'https://api.example.com',
    );
    expect(
      appReleaseBaseUriFromServerUrl('https://api.example.com/root').toString(),
      'https://api.example.com',
    );
  });

  test('loads latest app release metadata', () async {
    final repository = HttpAppUpdateRepository(baseUri: baseUri);

    final release = await repository.loadLatestRelease();

    expect(release.platform, 'android');
    expect(release.versionName, '0.1.1');
    expect(release.versionCode, 2);
    expect(release.apkSizeBytes, 35000000);
    expect(release.releaseNotes, ['新增检查更新', '优化发布流程']);
    expect(release.formattedApkSize, '33.4 MB');
  });

  test('throws stable HTTP exceptions for error responses', () async {
    final repository = HttpAppUpdateRepository(baseUri: baseUri);

    expect(
      () => repository.loadLatestRelease(platform: 'ios'),
      throwsA(
        isA<AppUpdateHttpException>()
            .having((error) => error.code, 'code', 'not_found')
            .having((error) => error.message, 'message', 'Not found'),
      ),
    );
  });
}

void _writeJson(
  HttpResponse response,
  int statusCode,
  Map<String, Object?> body,
) {
  response
    ..statusCode = statusCode
    ..headers.contentType = ContentType.json
    ..write(jsonEncode(body))
    ..close();
}
