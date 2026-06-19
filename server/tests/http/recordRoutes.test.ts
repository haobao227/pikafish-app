import { mkdir, writeFile } from 'node:fs/promises';
import { createServer, type Server } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';

import { AccessKeyRepository } from '../../src/auth/accessKeyRepository.js';
import { hashAccessKeySecret } from '../../src/auth/accessKeySecrets.js';
import { AccessKeyService } from '../../src/auth/accessKeyService.js';
import { createRecordRequestHandler } from '../../src/http/recordRoutes.js';
import { OnlineRecordCatalog } from '../../src/records/onlineRecordCatalog.js';

describe('online record HTTP routes', () => {
  let server: Server;
  let baseUrl: string;

  beforeEach(async () => {
    const root = await makeCatalogRoot();
    const accessKeyService = new AccessKeyService({
      repository: new AccessKeyRepository(await makeAccessKeyRoot())
    });
    const recordHandler = createRecordRequestHandler({
      legacyAccessKey: 'secret-key',
      accessKeyService,
      catalog: new OnlineRecordCatalog(root)
    });
    server = createServer(async (request, response) => {
      if (await recordHandler(request, response)) {
        return;
      }

      response.writeHead(418, { 'content-type': 'text/plain; charset=utf-8' });
      response.end('unhandled');
    });
    baseUrl = await listen(server);
  });

  afterEach(async () => {
    await closeServer(server);
  });

  test('serves categories, records, and PFC downloads', async () => {
    const categoriesResponse = await fetch(`${baseUrl}/api/records/categories`, {
      headers: { 'x-access-key': 'secret-key' }
    });
    const categoriesBody = await categoriesResponse.json();

    expect(categoriesResponse.status).toBe(200);
    expect(categoriesBody).toMatchObject({
      ok: true,
      categories: [
        {
          id: 'cat-midgame-wuliupao',
          title: '中局-五六炮攻杀技巧',
          recordCount: 2,
          locked: false
        }
      ]
    });

    const recordsResponse = await fetch(
      `${baseUrl}/api/records/categories/cat-midgame-wuliupao/records`,
      {
        headers: { 'x-access-key': 'secret-key' }
      }
    );
    const recordsBody = await recordsResponse.json();

    expect(recordsResponse.status).toBe(200);
    expect(recordsBody).toMatchObject({
      ok: true,
      categoryId: 'cat-midgame-wuliupao',
      records: [
        {
          id: 'rec-wuliupao-001',
          categoryId: 'cat-midgame-wuliupao',
          title: '五六炮8进4变',
          fileName: '五六炮8进4变.pfc'
        },
        {
          id: 'rec-locked',
          locked: false
        }
      ]
    });
    expect(recordsBody.records[0]).not.toHaveProperty('pfcPath');
    expect(recordsBody.records[0]).not.toHaveProperty('sortOrder');

    const downloadResponse = await fetch(
      `${baseUrl}/api/records/records/rec-wuliupao-001/download`,
      {
        headers: { 'x-access-key': 'secret-key' }
      }
    );
    const downloadBody = await downloadResponse.json();

    expect(downloadResponse.status).toBe(200);
    expect(downloadResponse.headers.get('content-type')).toContain('application/json');
    expect(downloadBody).toEqual({
      format: 'pikafish.pfc',
      record: { id: 'rec-wuliupao-001', title: '五六炮8进4变' }
    });
  });

  test('requires the access key', async () => {
    const response = await fetch(`${baseUrl}/api/records/categories`);

    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({
      ok: false,
      code: 'KEY_MISSING',
      message: '用户 Key 不能为空'
    });
  });

  test('maps route and catalog errors to stable response codes', async () => {
    const missingCategoryResponse = await fetch(
      `${baseUrl}/api/records/categories/missing/records`,
      {
        headers: { 'x-access-key': 'secret-key' }
      }
    );
    expect(missingCategoryResponse.status).toBe(404);
    expect(await missingCategoryResponse.json()).toMatchObject({
      ok: false,
      code: 'category_not_found'
    });

    const missingRecordResponse = await fetch(
      `${baseUrl}/api/records/records/missing/download`,
      {
        headers: { 'x-access-key': 'secret-key' }
      }
    );
    expect(missingRecordResponse.status).toBe(404);
    expect(await missingRecordResponse.json()).toMatchObject({
      ok: false,
      code: 'record_not_found'
    });

    const lockedResponse = await fetch(`${baseUrl}/api/records/records/rec-locked/download`, {
      headers: { 'x-user-key': 'pk_user_FREE' }
    });
    expect(lockedResponse.status).toBe(403);
    expect(await lockedResponse.json()).toMatchObject({
      ok: false,
      code: 'ENTITLEMENT_REQUIRED'
    });
  });

  test('handles record route method and path misses without consuming other routes', async () => {
    const methodResponse = await fetch(`${baseUrl}/api/records/categories`, {
      method: 'POST',
      headers: { 'x-access-key': 'secret-key' }
    });
    expect(methodResponse.status).toBe(405);
    expect(await methodResponse.json()).toMatchObject({
      ok: false,
      code: 'method_not_allowed'
    });

    const notFoundResponse = await fetch(`${baseUrl}/api/records/unknown`, {
      headers: { 'x-access-key': 'secret-key' }
    });
    expect(notFoundResponse.status).toBe(404);
    expect(await notFoundResponse.json()).toMatchObject({
      ok: false,
      code: 'not_found'
    });

    const outsideResponse = await fetch(`${baseUrl}/healthz`, {
      headers: { 'x-access-key': 'secret-key' }
    });
    expect(outsideResponse.status).toBe(418);
    expect(await outsideResponse.text()).toBe('unhandled');
  });
});

async function makeCatalogRoot() {
  const root = join(tmpdir(), `online-record-routes-${Date.now()}-${Math.random()}`);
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
          title: '五六炮8进4变',
          fileName: '五六炮8进4变.pfc',
          pfcPath: 'pfc/rec-wuliupao-001.pfc',
          version: 1,
          checksum: 'sha256:rec-wuliupao-001-v1',
          sizeBytes: 83,
          accessTier: 'free',
          entitlementKey: null,
          locked: false,
          sortOrder: 10,
          updatedAt: '2026-06-13T12:00:00.000+08:00'
        },
        {
          id: 'rec-locked',
          categoryId: 'cat-midgame-wuliupao',
          title: '付费棋谱占位',
          fileName: '付费棋谱占位.pfc',
          pfcPath: 'pfc/rec-locked.pfc',
          version: 1,
          checksum: 'sha256:rec-locked-v1',
          sizeBytes: 0,
          accessTier: 'paid',
          entitlementKey: 'course-midgame',
          locked: true,
          sortOrder: 20,
          updatedAt: '2026-06-13T12:00:00.000+08:00'
        }
      ]
    })
  );
  await writeFile(
    join(root, 'pfc', 'rec-wuliupao-001.pfc'),
    JSON.stringify({
      format: 'pikafish.pfc',
      record: { id: 'rec-wuliupao-001', title: '五六炮8进4变' }
    })
  );
  await writeFile(
    join(root, 'pfc', 'rec-locked.pfc'),
    JSON.stringify({
      format: 'pikafish.pfc',
      record: { id: 'rec-locked', title: '付费棋谱占位' }
    })
  );
  return root;
}

async function makeAccessKeyRoot() {
  const root = join(tmpdir(), `online-record-access-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  await writeFile(
    join(root, 'access-keys.json'),
    JSON.stringify({
      version: 1,
      keys: [
        {
          id: 'free-user',
          label: '免费用户',
          secretHash: hashAccessKeySecret('pk_user_FREE'),
          status: 'active',
          entitlements: ['records_free'],
          expiresAt: null,
          createdAt: '2026-06-19T00:00:00.000Z',
          updatedAt: '2026-06-19T00:00:00.000Z',
          lastUsedAt: null,
          note: ''
        }
      ]
    }),
    'utf8'
  );
  return root;
}

async function listen(server: Server): Promise<string> {
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();

  if (address === null || typeof address === 'string') {
    throw new Error('Expected HTTP server to listen on a TCP port');
  }

  return `http://127.0.0.1:${address.port}`;
}

async function closeServer(server: Server): Promise<void> {
  if (!server.listening) {
    return;
  }

  await new Promise<void>((resolve, reject) => {
    server.close((error) => {
      if (error) reject(error);
      else resolve();
    });
  });
}
