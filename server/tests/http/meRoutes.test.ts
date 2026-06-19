import { mkdir } from 'node:fs/promises';
import { createServer, type Server } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';

import { AccessKeyRepository } from '../../src/auth/accessKeyRepository.js';
import { hashAccessKeySecret } from '../../src/auth/accessKeySecrets.js';
import { AccessKeyService } from '../../src/auth/accessKeyService.js';
import { createMeRequestHandler } from '../../src/http/meRoutes.js';

describe('me routes', () => {
  let server: Server;
  let baseUrl: string;

  beforeEach(async () => {
    const repository = new AccessKeyRepository(await makeRoot());
    await repository.save({
      version: 1,
      keys: [
        {
          id: 'key_demo',
          label: '测试用户',
          secretHash: hashAccessKeySecret('pk_live_OK'),
          status: 'active',
          entitlements: ['online_engine'],
          expiresAt: null,
          createdAt: '2026-06-19T00:00:00.000Z',
          updatedAt: '2026-06-19T00:00:00.000Z',
          lastUsedAt: null,
          note: ''
        }
      ]
    });
    const handler = createMeRequestHandler({
      legacyAccessKey: 'legacy-secret',
      accessKeyService: new AccessKeyService({ repository })
    });
    server = createServer(async (request, response) => {
      if (await handler(request, response)) {
        return;
      }
      response.writeHead(404);
      response.end();
    });
    baseUrl = await listen(server);
  });

  afterEach(async () => closeServer(server));

  test('returns current user key permissions', async () => {
    const response = await fetch(`${baseUrl}/api/me`, {
      headers: { 'x-user-key': 'pk_live_OK' }
    });

    expect(response.status).toBe(200);
    expect(await response.json()).toMatchObject({
      ok: true,
      identity: {
        kind: 'user_key',
        keyId: 'key_demo',
        label: '测试用户',
        entitlements: ['online_engine'],
        expiresAt: null
      }
    });
  });

  test('allows legacy access key as full test permission', async () => {
    const response = await fetch(`${baseUrl}/api/me`, {
      headers: { 'x-access-key': 'legacy-secret' }
    });

    expect(response.status).toBe(200);
    expect(await response.json()).toMatchObject({
      ok: true,
      identity: { kind: 'legacy_access_key' }
    });
  });

  test('rejects invalid keys', async () => {
    const response = await fetch(`${baseUrl}/api/me`, {
      headers: { 'x-user-key': 'bad' }
    });

    expect(response.status).toBe(401);
    expect(await response.json()).toMatchObject({
      ok: false,
      code: 'KEY_INVALID'
    });
  });
});

async function makeRoot() {
  const root = join(tmpdir(), `me-routes-${Date.now()}-${Math.random()}`);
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
