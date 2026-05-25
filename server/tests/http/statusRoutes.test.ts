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
    expect(body).toMatchObject({
      ok: true,
      uptimeMs: 1500,
      connections: {
        active: 0
      },
      engine: {
        active: 1,
        max: 3,
        queued: 2,
        rejected: 4
      }
    });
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
      uptimeMs: 1500,
      sessions: []
    });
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
