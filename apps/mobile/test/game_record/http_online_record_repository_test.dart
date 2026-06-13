import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/data/http_online_record_repository.dart';

void main() {
  late HttpServer server;
  late Uri baseUri;
  late List<String> requestedPaths;

  setUp(() async {
    requestedPaths = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    server.listen((request) {
      requestedPaths.add(request.uri.path);
      if (request.headers.value('x-access-key') != 'secret') {
        _writeJson(request.response, 401, {
          'ok': false,
          'code': 'unauthorized',
          'message': 'Unauthorized',
        });
        return;
      }

      switch (request.uri.path) {
        case '/api/records/categories':
          _writeJson(request.response, 200, {
            'ok': true,
            'categories': [
              {
                'id': 'cat-midgame-wuliupao',
                'title': '中局-五六炮攻杀技巧',
                'sortOrder': 10,
                'recordCount': 1,
                'accessTier': 'free',
                'entitlementKey': null,
                'locked': false,
                'updatedAt': '2026-06-13T12:00:00.000+08:00',
              },
            ],
          });
        case '/api/records/categories/cat-midgame-wuliupao/records':
          _writeJson(request.response, 200, {
            'ok': true,
            'categoryId': 'cat-midgame-wuliupao',
            'records': [
              {
                'id': 'rec-wuliupao-001',
                'categoryId': 'cat-midgame-wuliupao',
                'title': '五六炮8进4变',
                'fileName': '五六炮8进4变.pfc',
                'version': 1,
                'checksum': 'sha256:rec-wuliupao-001-v1',
                'sizeBytes': 1684,
                'accessTier': 'free',
                'entitlementKey': null,
                'locked': false,
                'updatedAt': '2026-06-13T12:00:00.000+08:00',
              },
            ],
          });
        case '/api/records/records/rec-wuliupao-001/download':
          _writeJson(request.response, 200, {
            'format': 'pikafish.pfc',
            'pfcVersion': 1,
            'type': 'xiangqi_game',
            'id': 'remote-rec-wuliupao-001',
            'title': '五六炮8进4变',
            'createdAt': '2026-06-13T12:00:00.000+08:00',
            'updatedAt': '2026-06-13T12:00:00.000+08:00',
            'initialFen':
                'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
            'rootNodeId': 'root',
            'currentNodeId': 'root',
            'nodes': [
              {
                'id': 'root',
                'parentId': null,
                'ply': 0,
                'beforeFen': null,
                'afterFen':
                    'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
                'moveUci': null,
                'moveText': '开始',
                'comment': '',
                'children': [],
                'mainChildId': null,
              },
            ],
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

  test('maps websocket server URL to HTTP subscription base URL', () {
    expect(
      onlineRecordBaseUriFromServerUrl('ws://10.0.2.2:8787').toString(),
      'http://10.0.2.2:8787',
    );
    expect(
      onlineRecordBaseUriFromServerUrl('wss://api.example.com/ws').toString(),
      'https://api.example.com',
    );
    expect(
      onlineRecordBaseUriFromServerUrl(
        'https://api.example.com/root',
      ).toString(),
      'https://api.example.com',
    );
  });

  test(
    'loads categories, records, and enriches downloaded PFC metadata',
    () async {
      final repository = HttpOnlineRecordRepository(
        baseUri: baseUri,
        accessKey: 'secret',
      );

      final categories = await repository.loadCategories();
      final records = await repository.loadRecords(categories.single.id);
      final record = await repository.downloadRecord(records.single.id);

      expect(requestedPaths, [
        '/api/records/categories',
        '/api/records/categories/cat-midgame-wuliupao/records',
        '/api/records/records/rec-wuliupao-001/download',
      ]);
      expect(categories.single.title, '中局-五六炮攻杀技巧');
      expect(
        categories.single.updatedAt,
        DateTime.parse('2026-06-13T12:00:00+08:00'),
      );
      expect(records.single.title, '五六炮8进4变');
      expect(records.single.sizeBytes, 1684);
      expect(record.title, '五六炮8进4变');
      expect(record.source, 'subscription');
      expect(record.remoteRecordId, 'rec-wuliupao-001');
      expect(record.remoteCategoryId, 'cat-midgame-wuliupao');
      expect(record.remoteVersion, 1);
      expect(record.remoteChecksum, 'sha256:rec-wuliupao-001-v1');
      expect(record.downloadedAt, isNotNull);
    },
  );

  test('throws stable HTTP exceptions for server-side errors', () async {
    final repository = HttpOnlineRecordRepository(
      baseUri: baseUri,
      accessKey: 'wrong',
    );

    expect(
      repository.loadCategories,
      throwsA(
        isA<OnlineRecordHttpException>()
            .having((error) => error.code, 'code', 'unauthorized')
            .having((error) => error.message, 'message', 'Unauthorized'),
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
