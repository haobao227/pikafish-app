import { createServer, type Server } from 'node:http';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';

import { createStatusRequestHandler } from '../../src/http/statusRoutes.js';
import { ServerRuntimeState } from '../../src/runtime/serverRuntimeState.js';

describe('status HTTP routes', () => {
  let server: Server;
  let baseUrl: string;
  let runtimeState: ServerRuntimeState;

  beforeEach(async () => {
    runtimeState = new ServerRuntimeState({ now: () => 1_000 });
    server = createServer(
      createStatusRequestHandler({
        accessKey: 'secret-key',
        runtimeState,
        enginePool: {
          snapshot: () => ({
            active: 1,
            max: 3,
            queued: 2,
            rejected: 4
          })
        },
        now: () => 2_500
      })
    );
    baseUrl = await listen(server);
  });

  afterEach(async () => {
    await closeServer(server);
  });

  test('serves public health checks', async () => {
    const response = await fetch(`${baseUrl}/healthz`);
    const body = await response.json();

    expect(response.status).toBe(200);
    expect(body).toEqual({ ok: true, status: 'ok' });
    expect(body).not.toHaveProperty('sessions');
    expect(body).not.toHaveProperty('engine');
  });

  test('requires the access key for detailed status', async () => {
    const unauthorized = await fetch(`${baseUrl}/status`);

    expect(unauthorized.status).toBe(401);

    const response = await fetch(`${baseUrl}/status`, {
      headers: { 'x-access-key': 'secret-key' }
    });
    const body = await response.json();

    expect(response.status).toBe(200);
    expect(body).toMatchObject({
      ok: true,
      status: 'ok',
      serverTimeMs: 2500,
      uptimeMs: 1500,
      sessions: []
    });
  });

  test('accepts user keys for detailed status when user key auth is configured', async () => {
    const userKeyServer = createServer(
      createStatusRequestHandler({
        accessKey: 'secret-key',
        accessKeyService: {
          legacyIdentity: () => ({
            kind: 'legacy_access_key',
            keyId: 'legacy',
            label: 'ACCESS_KEY',
            entitlements: ['online_engine'],
            expiresAt: null
          }),
          validateSecret: async (secret) =>
            secret === 'pk_live_STATUS'
              ? {
                  ok: true,
                  identity: {
                    kind: 'user_key',
                    keyId: 'key_status',
                    label: 'Status Key',
                    entitlements: ['online_engine'],
                    expiresAt: null
                  },
                  key: {
                    id: 'key_status',
                    label: 'Status Key',
                    status: 'active',
                    entitlements: ['online_engine'],
                    expiresAt: null,
                    createdAt: '2026-06-19T00:00:00.000Z',
                    updatedAt: '2026-06-19T00:00:00.000Z',
                    lastUsedAt: null,
                    note: ''
                  }
                }
              : { ok: false, code: 'KEY_INVALID', message: '用户 Key 无效' }
        },
        runtimeState,
        now: () => 2_500
      })
    );
    const userKeyBaseUrl = await listen(userKeyServer);

    try {
      const response = await fetch(`${userKeyBaseUrl}/status`, {
        headers: { 'x-user-key': 'pk_live_STATUS' }
      });
      const body = await response.json();

      expect(response.status).toBe(200);
      expect(body).toMatchObject({ ok: true, status: 'ok' });
    } finally {
      await closeServer(userKeyServer);
    }
  });

  test('requires the access key for Prometheus metrics', async () => {
    const unauthorized = await fetch(`${baseUrl}/metrics`);

    expect(unauthorized.status).toBe(401);
  });

  test('serves Prometheus metrics for runtime and engine capacity', async () => {
    const response = await fetch(`${baseUrl}/metrics`, {
      headers: { 'x-access-key': 'secret-key' }
    });
    const body = await response.text();

    expect(response.status).toBe(200);
    expect(response.headers.get('content-type')).toContain('text/plain');
    expect(body).toContain('# TYPE pikafish_uptime_ms gauge');
    expect(body).toContain('pikafish_uptime_ms 1500');
    expect(body).toContain('pikafish_connections_active 0');
    expect(body).toContain('pikafish_connections_accepted_total 0');
    expect(body).toContain('pikafish_engine_active 1');
    expect(body).toContain('pikafish_engine_max 3');
    expect(body).toContain('pikafish_engine_queued 2');
    expect(body).toContain('pikafish_engine_rejected_total 4');
  });

  test('returns 404 for unknown HTTP paths', async () => {
    const response = await fetch(`${baseUrl}/missing`);

    expect(response.status).toBe(404);
  });
});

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
