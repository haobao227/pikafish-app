import { createServer, type Server } from 'node:http';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';
import WebSocket, { type WebSocketServer } from 'ws';

import { WebSocketGateway } from '../../src/gateway/websocketServer.js';
import { createStatusRequestHandler } from '../../src/http/statusRoutes.js';
import type { MultiPv, ServerMessage } from '../../src/protocol/messages.js';
import { ServerRuntimeState } from '../../src/runtime/serverRuntimeState.js';
import { probeServer } from '../../src/deploy/serverProbe.js';

describe('server deployment probe', () => {
  let server: Server;
  let wss: WebSocketServer;
  let baseUrl: string;

  beforeEach(async () => {
    const accessKey = 'secret-key';
    const runtimeState = new ServerRuntimeState();
    server = createServer(
      createStatusRequestHandler({
        accessKey,
        runtimeState
      })
    );
    wss = new WebSocketGateway({
      accessKey,
      sessionManager: new FakeSessionManager(),
      runtimeState
    }).attach(server);
    baseUrl = await listen(server);
  });

  afterEach(async () => {
    await closeWebSocketServer(wss);
    await closeServer(server);
  });

  test('checks health, protected status, and websocket authorization', async () => {
    const report = await probeServer({
      baseUrl,
      accessKey: 'secret-key',
      timeoutMs: 1000
    });

    expect(report).toMatchObject({
      ok: true,
      health: { ok: true, statusCode: 200 },
      status: { ok: true, statusCode: 200 },
      websocket: { ok: true, authorized: true }
    });
  });

  test('returns a failed report when the access key is wrong', async () => {
    const report = await probeServer({
      baseUrl,
      accessKey: 'wrong-key',
      timeoutMs: 1000
    });

    expect(report.ok).toBe(false);
    expect(report.status).toMatchObject({ ok: false, statusCode: 401 });
    expect(report.websocket).toMatchObject({ ok: false, authorized: false });
  });
});

class FakeSessionManager {
  create(send: (message: ServerMessage) => void): FakeSession {
    return new FakeSession(send);
  }
}

class FakeSession {
  constructor(private readonly send: (message: ServerMessage) => void) {}

  start(fen: string, multipv: MultiPv): void {
    this.send({ type: 'analysis_state', active: true, fen, multipv });
  }

  updatePosition(): void {}

  startPonder(): void {}

  ponderHit(): void {}

  stopPonder(): void {}

  stop(): void {}

  dispose(): void {}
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

async function closeWebSocketServer(wss: WebSocketServer): Promise<void> {
  for (const client of wss.clients) {
    client.terminate();
  }

  await new Promise<void>((resolve, reject) => {
    wss.close((error) => {
      if (error) reject(error);
      else resolve();
    });
  });
}
