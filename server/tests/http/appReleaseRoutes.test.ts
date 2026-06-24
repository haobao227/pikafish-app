import { mkdir, writeFile } from 'node:fs/promises';
import { createServer, type Server } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { afterEach, describe, expect, test } from 'vitest';

import { createAppReleaseRequestHandler } from '../../src/http/appReleaseRoutes.js';

describe('app release HTTP routes', () => {
  let server: Server | null = null;

  afterEach(async () => {
    if (server) {
      await closeServer(server);
      server = null;
    }
  });

  test('serves the latest Android release manifest', async () => {
    const root = await makeReleaseRoot();
    const handler = createAppReleaseRequestHandler({ root });
    const baseUrl = await listenWithHandler(handler);

    const response = await fetch(`${baseUrl}/api/app-release/latest?platform=android`);
    const body = await response.json();

    expect(response.status).toBe(200);
    expect(body).toEqual({
      ok: true,
      release: {
        platform: 'android',
        versionName: '0.1.1',
        versionCode: 2,
        apkUrl: 'https://download.example.test/pikafish-0.1.1.apk',
        apkSizeBytes: 35000000,
        sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        forceUpdate: false,
        releaseNotes: ['Add update dialog', 'Fix menu polish'],
        publishedAt: '2026-06-24T12:00:00.000+08:00'
      }
    });
  });

  test('maps missing release manifests to release_not_configured', async () => {
    const root = join(tmpdir(), `app-release-missing-${Date.now()}-${Math.random()}`);
    await mkdir(root, { recursive: true });
    const handler = createAppReleaseRequestHandler({ root });
    const baseUrl = await listenWithHandler(handler);

    const response = await fetch(`${baseUrl}/api/app-release/latest?platform=android`);
    const body = await response.json();

    expect(response.status).toBe(404);
    expect(body).toEqual({
      ok: false,
      code: 'release_not_configured',
      message: 'App release manifest is not configured'
    });
  });

  test('rejects unsupported platforms', async () => {
    const root = await makeReleaseRoot();
    const handler = createAppReleaseRequestHandler({ root });
    const baseUrl = await listenWithHandler(handler);

    const response = await fetch(`${baseUrl}/api/app-release/latest?platform=ios`);

    expect(response.status).toBe(400);
    expect(await response.json()).toEqual({
      ok: false,
      code: 'unsupported_platform',
      message: 'Unsupported app release platform'
    });
  });

  test('checks the method before reading release manifests', async () => {
    const root = await makeReleaseRoot();
    const handler = createAppReleaseRequestHandler({ root });
    const baseUrl = await listenWithHandler(handler);

    const response = await fetch(`${baseUrl}/api/app-release/latest`, {
      method: 'POST'
    });

    expect(response.status).toBe(405);
    expect(await response.json()).toMatchObject({
      ok: false,
      code: 'method_not_allowed'
    });
  });

  test('does not consume unrelated routes', async () => {
    const root = await makeReleaseRoot();
    const handler = createAppReleaseRequestHandler({ root });
    const baseUrl = await listenWithHandler(handler);

    const response = await fetch(`${baseUrl}/healthz`);

    expect(response.status).toBe(418);
    expect(await response.text()).toBe('unhandled');
  });

  async function listenWithHandler(
    handler: ReturnType<typeof createAppReleaseRequestHandler>
  ): Promise<string> {
    server = createServer(async (request, response) => {
      if (await handler(request, response)) {
        return;
      }

      response.writeHead(418, { 'content-type': 'text/plain; charset=utf-8' });
      response.end('unhandled');
    });
    return listen(server);
  }
});

async function makeReleaseRoot(): Promise<string> {
  const root = join(tmpdir(), `app-release-routes-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  await writeFile(
    join(root, 'android-latest.json'),
    `${JSON.stringify(
      {
        platform: 'android',
        versionName: '0.1.1',
        versionCode: 2,
        apkUrl: 'https://download.example.test/pikafish-0.1.1.apk',
        apkSizeBytes: 35000000,
        sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        forceUpdate: false,
        releaseNotes: ['Add update dialog', 'Fix menu polish'],
        publishedAt: '2026-06-24T12:00:00.000+08:00'
      },
      null,
      2
    )}\n`,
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
