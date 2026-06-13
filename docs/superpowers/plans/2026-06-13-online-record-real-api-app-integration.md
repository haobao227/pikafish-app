# 线上订阅真实接口 App 接入实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将当前线上订阅 mock 流程切换为真实 HTTP 接口，实现服务端分类、棋谱列表、PFC 下载和 App 保存链路。

**Architecture:** 服务端新增静态订阅目录读取器和 `/api/records` REST 路由，继续复用现有 Node HTTP 服务。App 端保留 `OnlineRecordRepository` 抽象，新增 `HttpOnlineRecordRepository`，默认从现有服务器地址推导订阅 API 地址，弹框 UI 不重写。

**Tech Stack:** Flutter/Dart `HttpClient`、Node.js/TypeScript、Vitest、Flutter widget/unit tests、现有 PFC JSON 格式。

---

## 文件结构

### 服务端

- Create: `server/src/records/onlineRecordCatalog.ts`
  - 读取和校验 `catalog.json`。
  - 提供 `listCategories()`、`listRecords(categoryId)`、`getRecord(recordId)`、`readPfc(recordId)`。
- Create: `server/src/http/recordRoutes.ts`
  - 处理 `/api/records/categories`、`/api/records/categories/:categoryId/records`、`/api/records/records/:recordId/download`。
  - 统一 JSON 错误响应。
- Modify: `server/src/http/statusRoutes.ts`
  - 导出 `writeJson()` 和 `writeText()`，或把共享 HTTP 响应帮助函数移到新文件。
- Create: `server/src/http/httpResponse.ts`
  - 如果不想扩大 `statusRoutes.ts` 职责，则把 `writeJson()`、`writeText()` 放这里。
- Modify: `server/src/index.ts`
  - 用组合 request handler 同时挂载状态路由和订阅路由。
- Modify: `server/src/config/env.ts`
  - 增加 `ONLINE_RECORD_ROOT`，默认 `data/online-records`。
- Create: `server/data/online-records/catalog.json`
  - 第一版真实接口示例数据。
- Create: `server/data/online-records/pfc/rec-wuliupao-001.pfc`
  - 示例 PFC 文件。
- Test: `server/tests/http/recordRoutes.test.ts`
  - 覆盖分类、列表、下载、鉴权、错误码。
- Test: `server/tests/records/onlineRecordCatalog.test.ts`
  - 覆盖目录读取、结构校验、路径逃逸防护。

### App

- Create: `apps/mobile/lib/features/game_record/data/http_online_record_repository.dart`
  - 真实 HTTP 实现。
  - 使用 `PfcCodec.decode()` 解析下载内容。
- Modify: `apps/mobile/lib/features/game_record/data/online_record_repository.dart`
  - 保留抽象和 mock，不塞 HTTP 逻辑。
- Modify: `apps/mobile/lib/app/pikafish_app.dart`
  - 默认使用 `HttpOnlineRecordRepository`，测试注入时仍可传 mock。
- Test: `apps/mobile/test/game_record/http_online_record_repository_test.dart`
  - 使用本地 `HttpServer` 验证真实 HTTP 仓库。
- Test: `apps/mobile/test/game_record/game_record_app_integration_test.dart`
  - 保持现有 mock 注入测试不变，新增一条 HTTP 仓库注入路径测试。

---

## Task 1: 服务端 catalog 读取器

**Files:**
- Create: `server/src/records/onlineRecordCatalog.ts`
- Test: `server/tests/records/onlineRecordCatalog.test.ts`

- [x] **Step 1: 写失败测试**

Create `server/tests/records/onlineRecordCatalog.test.ts`:

```ts
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';

import { describe, expect, test } from 'vitest';

import { OnlineRecordCatalog } from '../../src/records/onlineRecordCatalog.js';

describe('OnlineRecordCatalog', () => {
  test('loads categories and records from a static catalog', async () => {
    const root = await makeCatalogRoot();
    const catalog = new OnlineRecordCatalog(root);

    const categories = await catalog.listCategories();
    const records = await catalog.listRecords('cat-midgame-wuliupao');

    expect(categories).toHaveLength(1);
    expect(categories[0]).toMatchObject({
      id: 'cat-midgame-wuliupao',
      title: '中局-五六炮攻杀技巧',
      recordCount: 1,
      locked: false
    });
    expect(records).toHaveLength(1);
    expect(records[0]).toMatchObject({
      id: 'rec-wuliupao-001',
      categoryId: 'cat-midgame-wuliupao',
      title: '五六炮炮8进4变',
      fileName: '五六炮炮8进4变.pfc'
    });
  });

  test('rejects record files outside the catalog root', async () => {
    const root = await makeCatalogRoot({ pfcPath: '../escape.pfc' });
    const catalog = new OnlineRecordCatalog(root);

    await expect(catalog.readPfc('rec-wuliupao-001')).rejects.toThrow(
      'Record file must stay inside online record root'
    );
  });
});

async function makeCatalogRoot(options: { pfcPath?: string } = {}) {
  const root = join(tmpdir(), `online-records-${Date.now()}-${Math.random()}`);
  await mkdir(join(root, 'pfc'), { recursive: true });
  await writeFile(
    join(root, 'catalog.json'),
    JSON.stringify({
      version: 1,
      updatedAt: '2026-06-13T12:00:00.000+08:00',
      categories: [
        {
          id: 'cat-midgame-wuliupao',
          title: '中局-五六炮攻杀技巧',
          sortOrder: 10,
          accessTier: 'free',
          entitlementKey: null,
          locked: false,
          updatedAt: '2026-06-13T12:00:00.000+08:00'
        }
      ],
      records: [
        {
          id: 'rec-wuliupao-001',
          categoryId: 'cat-midgame-wuliupao',
          title: '五六炮炮8进4变',
          fileName: '五六炮炮8进4变.pfc',
          pfcPath: options.pfcPath ?? 'pfc/rec-wuliupao-001.pfc',
          version: 1,
          checksum: 'sha256:rec-wuliupao-001-v1',
          sizeBytes: 58320,
          accessTier: 'free',
          entitlementKey: null,
          locked: false,
          sortOrder: 10,
          updatedAt: '2026-06-13T12:00:00.000+08:00'
        }
      ]
    })
  );
  await writeFile(join(root, 'pfc', 'rec-wuliupao-001.pfc'), '{"format":"pikafish.pfc"}');
  return root;
}
```

- [x] **Step 2: 运行测试确认失败**

Run:

```powershell
npm test -- --run tests/records/onlineRecordCatalog.test.ts
```

Expected: fail because `server/src/records/onlineRecordCatalog.ts` does not exist.

- [x] **Step 3: 实现 catalog 读取器**

Create `server/src/records/onlineRecordCatalog.ts`:

```ts
import { readFile } from 'node:fs/promises';
import { resolve, sep } from 'node:path';

import { z } from 'zod';

const categorySchema = z.object({
  id: z.string().min(1),
  title: z.string().min(1),
  sortOrder: z.number().int(),
  accessTier: z.string().min(1),
  entitlementKey: z.string().min(1).nullable(),
  locked: z.boolean(),
  updatedAt: z.string().min(1)
});

const recordSchema = z.object({
  id: z.string().min(1),
  categoryId: z.string().min(1),
  title: z.string().min(1),
  fileName: z.string().min(1),
  pfcPath: z.string().min(1),
  version: z.number().int().positive(),
  checksum: z.string().min(1),
  sizeBytes: z.number().int().min(0),
  accessTier: z.string().min(1),
  entitlementKey: z.string().min(1).nullable(),
  locked: z.boolean(),
  sortOrder: z.number().int(),
  updatedAt: z.string().min(1)
});

const catalogSchema = z.object({
  version: z.literal(1),
  updatedAt: z.string().min(1),
  categories: z.array(categorySchema),
  records: z.array(recordSchema)
});

export type OnlineRecordCategoryDto = z.infer<typeof categorySchema> & { recordCount: number };
export type OnlineRecordSummaryDto = Omit<z.infer<typeof recordSchema>, 'pfcPath' | 'sortOrder'>;

type CatalogData = z.infer<typeof catalogSchema>;

export class OnlineRecordCatalog {
  constructor(private readonly root: string) {}

  async listCategories(): Promise<OnlineRecordCategoryDto[]> {
    const catalog = await this.loadCatalog();
    return catalog.categories
      .map((category) => ({
        ...category,
        recordCount: catalog.records.filter((record) => record.categoryId === category.id).length
      }))
      .sort((left, right) => left.sortOrder - right.sortOrder);
  }

  async listRecords(categoryId: string): Promise<OnlineRecordSummaryDto[]> {
    const catalog = await this.loadCatalog();
    if (!catalog.categories.some((category) => category.id === categoryId)) {
      throw new OnlineRecordCatalogError('category_not_found', 'Category not found');
    }
    return catalog.records
      .filter((record) => record.categoryId === categoryId)
      .sort((left, right) => left.sortOrder - right.sortOrder)
      .map(({ pfcPath, sortOrder, ...record }) => record);
  }

  async getRecord(recordId: string): Promise<OnlineRecordSummaryDto> {
    const catalog = await this.loadCatalog();
    const record = catalog.records.find((item) => item.id === recordId);
    if (!record) {
      throw new OnlineRecordCatalogError('record_not_found', 'Record not found');
    }
    const { pfcPath, sortOrder, ...summary } = record;
    return summary;
  }

  async readPfc(recordId: string): Promise<string> {
    const catalog = await this.loadCatalog();
    const record = catalog.records.find((item) => item.id === recordId);
    if (!record) {
      throw new OnlineRecordCatalogError('record_not_found', 'Record not found');
    }
    if (record.locked) {
      throw new OnlineRecordCatalogError('record_locked', 'Record is locked');
    }
    const rootPath = resolve(this.root);
    const filePath = resolve(rootPath, record.pfcPath);
    if (filePath !== rootPath && !filePath.startsWith(`${rootPath}${sep}`)) {
      throw new Error('Record file must stay inside online record root');
    }
    return readFile(filePath, 'utf8');
  }

  private async loadCatalog(): Promise<CatalogData> {
    const raw = await readFile(resolve(this.root, 'catalog.json'), 'utf8');
    const parsed = catalogSchema.parse(JSON.parse(raw));
    this.validateCatalog(parsed);
    return parsed;
  }

  private validateCatalog(catalog: CatalogData): void {
    const categoryIds = new Set<string>();
    for (const category of catalog.categories) {
      if (categoryIds.has(category.id)) throw new Error(`Duplicate category id: ${category.id}`);
      categoryIds.add(category.id);
    }
    const recordIds = new Set<string>();
    for (const record of catalog.records) {
      if (recordIds.has(record.id)) throw new Error(`Duplicate record id: ${record.id}`);
      if (!categoryIds.has(record.categoryId)) {
        throw new Error(`Missing category for record: ${record.id}`);
      }
      recordIds.add(record.id);
    }
  }
}

export class OnlineRecordCatalogError extends Error {
  constructor(
    readonly code: 'category_not_found' | 'record_not_found' | 'record_locked',
    message: string
  ) {
    super(message);
  }
}
```

- [x] **Step 4: 运行测试确认通过**

Run:

```powershell
npm test -- --run tests/records/onlineRecordCatalog.test.ts
```

Expected: both catalog tests pass.

- [x] **Step 5: 提交**

```powershell
git add server/src/records/onlineRecordCatalog.ts server/tests/records/onlineRecordCatalog.test.ts
git commit -m "Add online record catalog reader"
```

---

## Task 2: 服务端 REST 路由

**Files:**
- Create: `server/src/http/httpResponse.ts`
- Create: `server/src/http/recordRoutes.ts`
- Modify: `server/src/http/statusRoutes.ts`
- Modify: `server/src/index.ts`
- Modify: `server/src/config/env.ts`
- Test: `server/tests/http/recordRoutes.test.ts`

- [x] **Step 1: 写路由测试**

Create `server/tests/http/recordRoutes.test.ts` with tests that start `createServer(createRecordRequestHandler(...))`, call the three endpoints, and assert:

```ts
expect(response.status).toBe(200);
expect(body.ok).toBe(true);
expect(body.categories[0].title).toBe('中局-五六炮攻杀技巧');
```

Also test unauthorized requests:

```ts
const response = await fetch(`${baseUrl}/api/records/categories`);
expect(response.status).toBe(401);
expect(await response.json()).toMatchObject({
  ok: false,
  code: 'unauthorized'
});
```

- [x] **Step 2: 运行测试确认失败**

Run:

```powershell
npm test -- --run tests/http/recordRoutes.test.ts
```

Expected: fail because `recordRoutes.ts` does not exist.

- [x] **Step 3: 创建 HTTP 响应帮助函数**

Create `server/src/http/httpResponse.ts`:

```ts
import type { ServerResponse } from 'node:http';

export function writeJson(response: ServerResponse, statusCode: number, body: unknown): void {
  response.writeHead(statusCode, { 'content-type': 'application/json; charset=utf-8' });
  response.end(JSON.stringify(body));
}

export function writeText(response: ServerResponse, statusCode: number, body: string): void {
  response.writeHead(statusCode, {
    'content-type': 'text/plain; version=0.0.4; charset=utf-8'
  });
  response.end(body);
}
```

Modify `server/src/http/statusRoutes.ts` to import these helpers and remove its private helper copies.

- [x] **Step 4: 创建订阅路由**

Create `server/src/http/recordRoutes.ts`:

```ts
import type { IncomingMessage, ServerResponse } from 'node:http';

import {
  OnlineRecordCatalog,
  OnlineRecordCatalogError
} from '../records/onlineRecordCatalog.js';
import { writeJson } from './httpResponse.js';

export interface RecordRequestHandlerOptions {
  accessKey: string;
  catalog: OnlineRecordCatalog;
}

export function createRecordRequestHandler(options: RecordRequestHandlerOptions) {
  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (!url.pathname.startsWith('/api/records/')) {
      return false;
    }
    if (request.method !== 'GET') {
      writeJson(response, 405, { ok: false, code: 'method_not_allowed', message: 'Method not allowed' });
      return true;
    }
    if (request.headers['x-access-key'] !== options.accessKey) {
      writeJson(response, 401, { ok: false, code: 'unauthorized', message: 'Unauthorized' });
      return true;
    }

    try {
      if (url.pathname === '/api/records/categories') {
        writeJson(response, 200, { ok: true, categories: await options.catalog.listCategories() });
        return true;
      }

      const categoryMatch = url.pathname.match(/^\/api\/records\/categories\/([^/]+)\/records$/);
      if (categoryMatch) {
        const categoryId = decodeURIComponent(categoryMatch[1]);
        writeJson(response, 200, {
          ok: true,
          categoryId,
          records: await options.catalog.listRecords(categoryId)
        });
        return true;
      }

      const downloadMatch = url.pathname.match(/^\/api\/records\/records\/([^/]+)\/download$/);
      if (downloadMatch) {
        const body = await options.catalog.readPfc(decodeURIComponent(downloadMatch[1]));
        response.writeHead(200, { 'content-type': 'application/json; charset=utf-8' });
        response.end(body);
        return true;
      }

      writeJson(response, 404, { ok: false, code: 'not_found', message: 'Not found' });
      return true;
    } catch (error) {
      if (error instanceof OnlineRecordCatalogError) {
        const statusCode = error.code === 'record_locked' ? 403 : 404;
        writeJson(response, statusCode, { ok: false, code: error.code, message: error.message });
        return true;
      }
      writeJson(response, 500, { ok: false, code: 'catalog_invalid', message: 'Online record catalog error' });
      return true;
    }
  };
}
```

- [x] **Step 5: 组合 HTTP handler**

Modify `server/src/index.ts` to instantiate `OnlineRecordCatalog` and call the record handler before the status handler:

```ts
const statusHandler = createStatusRequestHandler({
  accessKey: env.ACCESS_KEY,
  runtimeState,
  enginePool
});
const recordHandler = createRecordRequestHandler({
  accessKey: env.ACCESS_KEY,
  catalog: new OnlineRecordCatalog(env.ONLINE_RECORD_ROOT)
});

const httpServer = createServer(async (request, response) => {
  if (await recordHandler(request, response)) return;
  statusHandler(request, response);
});
```

Modify `server/src/config/env.ts`:

```ts
ONLINE_RECORD_ROOT: stringFromEnv('data/online-records'),
```

- [x] **Step 6: 运行服务端测试**

Run:

```powershell
npm test -- --run tests/records/onlineRecordCatalog.test.ts tests/http/recordRoutes.test.ts tests/http/statusRoutes.test.ts
npm run typecheck
```

Expected: all selected tests and typecheck pass.

- [x] **Step 7: 提交**

```powershell
git add server/src server/tests
git commit -m "Expose online record HTTP routes"
```

---

## Task 3: 服务端示例订阅数据

**Files:**
- Create: `server/data/online-records/catalog.json`
- Create: `server/data/online-records/pfc/rec-wuliupao-001.pfc`
- Modify: `server/.env.example`

- [x] **Step 1: 创建示例目录**

Create `server/data/online-records/catalog.json` using the exact structure from the design doc, with one category and one record.

Create `server/data/online-records/pfc/rec-wuliupao-001.pfc` containing a valid `pikafish.pfc` JSON exported from the current PFC schema. The record should include:

```json
{
  "source": "subscription",
  "remoteRecordId": "rec-wuliupao-001",
  "remoteCategoryId": "cat-midgame-wuliupao",
  "remoteVersion": 1,
  "remoteChecksum": "sha256:rec-wuliupao-001-v1"
}
```

- [x] **Step 2: 更新环境示例**

Add to `server/.env.example`:

```text
# 线上订阅棋谱根目录，里面包含 catalog.json 和 pfc 子目录。
ONLINE_RECORD_ROOT=data/online-records
```

- [x] **Step 3: 本地启动验证**

Run:

```powershell
npm run build
node dist/index.js
```

In another terminal:

```powershell
curl -H "x-access-key: local-test-key" http://127.0.0.1:8787/api/records/categories
```

Expected: response contains `"ok":true` and category title `中局-五六炮攻杀技巧`.

- [x] **Step 4: 提交**

```powershell
git add server/data/online-records server/.env.example
git commit -m "Add sample online record catalog"
```

---

## Task 4: App HTTP 仓库

**Files:**
- Create: `apps/mobile/lib/features/game_record/data/http_online_record_repository.dart`
- Test: `apps/mobile/test/game_record/http_online_record_repository_test.dart`

- [x] **Step 1: 写 HTTP 仓库测试**

Create `apps/mobile/test/game_record/http_online_record_repository_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/data/http_online_record_repository.dart';

void main() {
  late HttpServer server;
  late Uri baseUri;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    server.listen((request) {
      if (request.headers.value('x-access-key') != 'secret') {
        request.response
          ..statusCode = 401
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ok': false, 'code': 'unauthorized', 'message': 'Unauthorized'}))
          ..close();
        return;
      }
      if (request.uri.path == '/api/records/categories') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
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
                'updatedAt': '2026-06-13T12:00:00.000+08:00'
              }
            ]
          }))
          ..close();
        return;
      }
      if (request.uri.path == '/api/records/categories/cat-midgame-wuliupao/records') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'ok': true,
            'categoryId': 'cat-midgame-wuliupao',
            'records': [
              {
                'id': 'rec-wuliupao-001',
                'categoryId': 'cat-midgame-wuliupao',
                'title': '五六炮炮8进4变',
                'fileName': '五六炮炮8进4变.pfc',
                'version': 1,
                'checksum': 'sha256:rec-wuliupao-001-v1',
                'sizeBytes': 58320,
                'accessTier': 'free',
                'entitlementKey': null,
                'locked': false,
                'updatedAt': '2026-06-13T12:00:00.000+08:00'
              }
            ]
          }))
          ..close();
        return;
      }
      if (request.uri.path == '/api/records/records/rec-wuliupao-001/download') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'format': 'pikafish.pfc',
            'pfcVersion': 1,
            'record': {
              'id': 'remote-rec',
              'title': '五六炮炮8进4变',
              'createdAt': '2026-06-13T12:00:00.000+08:00',
              'updatedAt': '2026-06-13T12:00:00.000+08:00',
              'tree': {
                'initialFen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
                'root': {'id': 'root', 'move': null, 'comment': '', 'children': []}
              }
            }
          }))
          ..close();
        return;
      }
      request.response
        ..statusCode = 404
        ..close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  test('loads categories, records, and downloads PFC', () async {
    final repository = HttpOnlineRecordRepository(baseUri: baseUri, accessKey: 'secret');

    final categories = await repository.loadCategories();
    final records = await repository.loadRecords(categories.single.id);
    final record = await repository.downloadRecord(records.single.id);

    expect(categories.single.title, '中局-五六炮攻杀技巧');
    expect(records.single.title, '五六炮炮8进4变');
    expect(record.title, '五六炮炮8进4变');
    expect(record.remoteRecordId, 'rec-wuliupao-001');
    expect(record.remoteCategoryId, 'cat-midgame-wuliupao');
    expect(record.remoteVersion, 1);
    expect(record.source, 'subscription');
  });
}
```

- [x] **Step 2: 运行测试确认失败**

Run:

```powershell
flutter test test/game_record/http_online_record_repository_test.dart
```

Expected: fail because `HttpOnlineRecordRepository` does not exist.

- [x] **Step 3: 实现 HTTP 仓库**

Create `apps/mobile/lib/features/game_record/data/http_online_record_repository.dart`:

```dart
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
    if (categories is! List) throw const FormatException('Invalid categories response');
    return categories.map((item) => _categoryFromJson(_asMap(item))).toList(growable: false);
  }

  @override
  Future<List<OnlineRecordSummary>> loadRecords(String categoryId) async {
    final body = await _getJson('/api/records/categories/${Uri.encodeComponent(categoryId)}/records');
    final records = body['records'];
    if (records is! List) throw const FormatException('Invalid records response');
    final summaries = records.map((item) => _summaryFromJson(_asMap(item))).toList(growable: false);
    for (final summary in summaries) {
      _summariesById[summary.id] = summary;
    }
    return summaries;
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) async {
    final text = await _getText('/api/records/records/${Uri.encodeComponent(recordId)}/download');
    final record = PfcCodec.decode(text);
    final summary = _summariesById[recordId];
    return record.copyWith(
      source: record.source ?? 'subscription',
      remoteRecordId: record.remoteRecordId ?? summary?.id ?? recordId,
      remoteCategoryId: record.remoteCategoryId ?? summary?.categoryId,
      remoteVersion: record.remoteVersion ?? summary?.version,
      remoteChecksum: record.remoteChecksum ?? summary?.checksum,
      downloadedAt: DateTime.now(),
    );
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final text = await _getText(path);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) throw const FormatException('Expected JSON object');
    if (decoded['ok'] == false) throw OnlineRecordHttpException.fromJson(decoded);
    return decoded;
  }

  Future<String> _getText(String path) async {
    final client = _clientFactory()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(baseUri.resolve(path));
      if (accessKey.trim().isNotEmpty) request.headers.set('x-access-key', accessKey.trim());
      final response = await request.close().timeout(const Duration(seconds: 15));
      final text = await utf8.decodeStream(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) throw OnlineRecordHttpException.fromJson(decoded);
        throw OnlineRecordHttpException('http_${response.statusCode}', 'HTTP ${response.statusCode}');
      }
      return text;
    } finally {
      client.close(force: true);
    }
  }
}

class OnlineRecordHttpException implements Exception {
  const OnlineRecordHttpException(this.code, this.message);

  factory OnlineRecordHttpException.fromJson(Map<String, dynamic> json) {
    return OnlineRecordHttpException(
      json['code'] is String ? json['code'] as String : 'unknown',
      json['message'] is String ? json['message'] as String : 'Request failed',
    );
  }

  final String code;
  final String message;

  @override
  String toString() => 'OnlineRecordHttpException($code, $message)';
}
```

Add private JSON helper functions in the same file:

```dart
Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('Expected JSON object');
}
```

Implement `_categoryFromJson()` and `_summaryFromJson()` with strict field reads matching `OnlineRecordCategory` and `OnlineRecordSummary`.

- [x] **Step 4: 运行 App HTTP 仓库测试**

Run:

```powershell
flutter test test/game_record/http_online_record_repository_test.dart
```

Expected: all tests pass.

- [x] **Step 5: 提交**

```powershell
git add apps/mobile/lib/features/game_record/data/http_online_record_repository.dart apps/mobile/test/game_record/http_online_record_repository_test.dart
git commit -m "Add HTTP online record repository"
```

---

## Task 5: App 默认接入真实 HTTP 仓库

**Files:**
- Modify: `apps/mobile/lib/app/pikafish_app.dart`
- Test: `apps/mobile/test/game_record/game_record_app_integration_test.dart`

- [x] **Step 1: 增加 URI 推导测试**

Add tests near the App integration tests or in `http_online_record_repository_test.dart`:

```dart
test('maps websocket server URL to HTTP subscription base URL', () {
  expect(onlineRecordBaseUriFromServerUrl('ws://10.0.2.2:8787').toString(), 'http://10.0.2.2:8787');
  expect(onlineRecordBaseUriFromServerUrl('wss://api.example.com/ws').toString(), 'https://api.example.com');
});
```

- [x] **Step 2: 实现 URI 推导函数**

Add to `http_online_record_repository.dart`:

```dart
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
```

- [x] **Step 3: 默认使用 HTTP 仓库**

Modify `apps/mobile/lib/app/pikafish_app.dart`:

```dart
_onlineRecordRepository =
    widget.onlineRecordRepository ??
    HttpOnlineRecordRepository(
      baseUri: onlineRecordBaseUriFromServerUrl(_settings.serverUrl),
      accessKey: _settings.accessKey.isEmpty ? widget.accessKey : _settings.accessKey,
    );
```

Keep the constructor injection. Tests can continue passing `MockOnlineRecordRepository` or a fake repository.

- [x] **Step 4: 映射错误提示**

In `_openOnlineSubscriptions()`, catch `OnlineRecordHttpException`:

```dart
} on OnlineRecordHttpException catch (error) {
  _showSnackBar(_onlineRecordErrorMessage(error.code));
}
```

Add:

```dart
String _onlineRecordErrorMessage(String code) {
  return switch (code) {
    'unauthorized' => '订阅接口未授权',
    'record_locked' => '棋谱无下载权限',
    'category_not_found' => '分类不存在',
    'record_not_found' => '棋谱不存在',
    _ => '棋谱下载失败',
  };
}
```

- [x] **Step 5: 运行 App 测试**

Run:

```powershell
flutter test test/game_record/http_online_record_repository_test.dart test/game_record/game_record_app_integration_test.dart
flutter analyze
```

Expected: tests and analyze pass.

- [x] **Step 6: 提交**

```powershell
git add apps/mobile/lib/app/pikafish_app.dart apps/mobile/lib/features/game_record/data/http_online_record_repository.dart apps/mobile/test/game_record
git commit -m "Wire online subscriptions to HTTP"
```

---

## Task 6: 端到端本地联调

**Files:**
- Modify: `plan.md`

- [x] **Step 1: 构建服务端**

Run:

```powershell
cd D:\js\pikafish_app\server
npm run build
```

Expected: TypeScript build succeeds.

- [x] **Step 2: 启动服务端**

Run:

```powershell
$env:ACCESS_KEY='local-test-key'
$env:ONLINE_RECORD_ROOT='data/online-records'
npm run dev
```

Expected: server listens on port `8787`.

- [x] **Step 3: 验证接口**

Run:

```powershell
curl -H "x-access-key: local-test-key" http://127.0.0.1:8787/api/records/categories
curl -H "x-access-key: local-test-key" http://127.0.0.1:8787/api/records/categories/cat-midgame-wuliupao/records
curl -H "x-access-key: local-test-key" http://127.0.0.1:8787/api/records/records/rec-wuliupao-001/download
```

Expected: first two responses contain `"ok":true`; download response contains `"format":"pikafish.pfc"`.

- [x] **Step 4: 构建 APK**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record
flutter build apk --debug
```

Expected: tests pass and `build/app/outputs/flutter-apk/app-debug.apk` is created.

- [ ] **Step 5: 手动验收**

On emulator:

1. 设置服务器地址为 `ws://10.0.2.2:8787`。
2. 设置 access key 为 `local-test-key`。
3. 打开菜单，点击 `线上订阅`。
4. 看到真实分类。
5. 进入分类，看到真实棋谱。
6. 选中棋谱，点击 `下载`。
7. 打开 `局面 & 棋谱 -> 打开棋谱 -> 已保存`。
8. 看到下载的棋谱。

- [x] **Step 6: 更新计划清单**

Modify `plan.md`:

```markdown
- ✅ 线上订阅真实 HTTP 接口第一版：分类列表、棋谱列表、下载接口和 App 接入
- ❌ 线上订阅版本更新提醒
- ❌ 线上订阅搜索/筛选/排序
- ❌ 线上订阅批量下载
- ❌ 线上订阅账号权限校验
```

- [x] **Step 7: 最终验证并提交**

Run:

```powershell
npm test
npm run typecheck
flutter test test/game_record
flutter analyze
git status --short
```

Expected: server tests pass, server typecheck passes, Flutter tests pass, analyze has no issues, and only intended files are modified before commit.

Commit:

```powershell
git add server apps/mobile plan.md
git commit -m "Connect online subscriptions to real API"
```

---

## Self-review

- Spec coverage: endpoints, static catalog, access key, App HTTP repository, save-to-saved flow, overwrite by remote id, and error mapping are covered.
- Scope boundary: Web 后台、CBF 转 PFC、账号付费、版本更新提醒 are intentionally outside this stage.
- Type consistency: plan uses `OnlineRecordCategory`, `OnlineRecordSummary`, `OnlineRecordRepository`, `HttpOnlineRecordRepository`, `OnlineRecordHttpException`, and existing `PfcCodec`.
- Verification: service-side Vitest/typecheck and App-side Flutter tests/analyze/build are included.
