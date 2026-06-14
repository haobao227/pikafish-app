import { mkdir } from 'node:fs/promises';
import { createServer, type Server } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';

import { createAdminRequestHandler } from '../../src/admin/adminRoutes.js';

describe('admin HTTP routes', () => {
  let server: Server;
  let baseUrl: string;

  beforeEach(async () => {
    const root = await makeAdminRouteRoot();
    const handler = createAdminRequestHandler({
      adminToken: 'secret-admin',
      importRoot: join(root, 'online-record-import'),
      outputRoot: join(root, 'online-records'),
      adminDataRoot: join(root, 'admin')
    });

    server = createServer(async (request, response) => {
      if (await handler(request, response)) {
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

  test('requires admin token for admin routes', async () => {
    const response = await fetch(`${baseUrl}/api/admin/me`);

    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    });
  });

  test('returns the current admin identity', async () => {
    const response = await fetch(`${baseUrl}/api/admin/me`, {
      headers: adminHeaders()
    });

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({
      ok: true,
      admin: { name: 'admin' }
    });
  });

  test('creates a category, uploads CBF, and publishes online records', async () => {
    const categoryResponse = await postJson(`${baseUrl}/api/admin/records/categories`, {
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题',
      sortOrder: 10,
      accessTier: 'free',
      entitlementKey: null,
      locked: false
    });
    const categoryBody = await categoryResponse.json();

    expect(categoryResponse.status).toBe(200);
    expect(categoryBody).toMatchObject({
      ok: true,
      category: {
        title: '中局-顺炮专题',
        sourceDir: '中局-顺炮专题'
      }
    });

    const uploadResponse = await postJson(
      `${baseUrl}/api/admin/records/categories/${categoryBody.category.id}/uploads`,
      {
        fileName: '测试棋谱.cbf',
        contentBase64: Buffer.from(validCbf, 'utf8').toString('base64')
      }
    );
    const uploadBody = await uploadResponse.json();

    expect(uploadResponse.status).toBe(200);
    expect(uploadBody).toMatchObject({
      ok: true,
      source: {
        fileName: '测试棋谱.cbf',
        sizeBytes: Buffer.byteLength(validCbf, 'utf8')
      }
    });

    const publishResponse = await postJson(`${baseUrl}/api/admin/records/publish`, {});
    const publishBody = await publishResponse.json();

    expect(publishResponse.status).toBe(200);
    expect(publishBody).toMatchObject({
      ok: true,
      result: {
        categoryCount: 1,
        successCount: 1,
        failureCount: 0,
        failures: []
      }
    });

    const overviewResponse = await fetch(`${baseUrl}/api/admin/overview`, {
      headers: adminHeaders()
    });
    expect(overviewResponse.status).toBe(200);
    expect(await overviewResponse.json()).toMatchObject({
      ok: true,
      overview: {
        categoryCount: 1,
        recordCount: 1,
        lastImport: {
          result: {
            successCount: 1
          }
        }
      }
    });
  });

  test('does not consume non-admin routes', async () => {
    const response = await fetch(`${baseUrl}/healthz`, {
      headers: adminHeaders()
    });

    expect(response.status).toBe(418);
    expect(await response.text()).toBe('unhandled');
  });
});

function adminHeaders(): HeadersInit {
  return { 'x-admin-token': 'secret-admin' };
}

async function postJson(url: string, body: unknown): Promise<Response> {
  return fetch(url, {
    method: 'POST',
    headers: {
      ...adminHeaders(),
      'content-type': 'application/json'
    },
    body: JSON.stringify(body)
  });
}

async function makeAdminRouteRoot(): Promise<string> {
  const root = join(tmpdir(), `admin-routes-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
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

const validCbf = `<?xml version="1.0" encoding="UTF-8"?>
<ChineseChessRecord Version="1.0">
  <Head>
    <Name>测试棋谱</Name>
    <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
  </Head>
  <MoveList>
    <Move value="00-00" />
    <Move value="77-47"><![CDATA[第一步注释]]></Move>
  </MoveList>
</ChineseChessRecord>`;
