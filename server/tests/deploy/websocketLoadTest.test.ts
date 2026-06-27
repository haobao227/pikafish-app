import { createServer, type Server } from 'node:http';

import { afterEach, describe, expect, test } from 'vitest';
import WebSocket, { WebSocketServer } from 'ws';

import { runWebSocketLoadTest } from '../../src/deploy/websocketLoadTest.js';

const testFen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1';

describe('websocket load test', () => {
  let server: Server | undefined;
  let wss: WebSocketServer | undefined;

  afterEach(async () => {
    if (wss !== undefined) {
      for (const client of wss.clients) {
        client.terminate();
      }
      await new Promise<void>((resolve, reject) => {
        wss?.close((error) => {
          if (error) reject(error);
          else resolve();
        });
      });
      wss = undefined;
    }

    if (server !== undefined && server.listening) {
      await new Promise<void>((resolve, reject) => {
        server?.close((error) => {
          if (error) reject(error);
          else resolve();
        });
      });
      server = undefined;
    }
  });

  test('runs several authorized clients and summarizes analysis updates', async () => {
    ({ server, wss } = await createFakeAnalysisServer({ expectedKey: 'load-key', depth: 4 }));

    const report = await runWebSocketLoadTest({
      url: await serverUrl(server),
      auth: { field: 'userKey', value: 'load-key' },
      fen: testFen,
      multipv: 2,
      clients: 3,
      targetDepth: 4,
      clientTimeoutMs: 1000,
      staggerMs: 0
    });

    expect(report.ok).toBe(true);
    expect(report.totals).toMatchObject({
      requestedClients: 3,
      completedClients: 3,
      failedClients: 0,
      totalUpdates: 12,
      maxDepth: 4
    });
    expect(report.totals.averageFirstUpdateMs).toBeGreaterThanOrEqual(0);
    expect(report.clients).toHaveLength(3);
    expect(report.clients.every((client) => client.authorized && client.ok)).toBe(true);
  });

  test('marks unauthorized clients as failures with error codes', async () => {
    ({ server, wss } = await createFakeAnalysisServer({ expectedKey: 'right-key', depth: 2 }));

    const report = await runWebSocketLoadTest({
      url: await serverUrl(server),
      auth: { field: 'userKey', value: 'wrong-key' },
      fen: testFen,
      multipv: 1,
      clients: 2,
      targetDepth: 2,
      clientTimeoutMs: 1000,
      staggerMs: 0
    });

    expect(report.ok).toBe(false);
    expect(report.totals).toMatchObject({
      requestedClients: 2,
      completedClients: 0,
      failedClients: 2,
      totalUpdates: 0,
      maxDepth: 0,
      errorsByCode: {
        AUTH_REQUIRED: 2
      }
    });
  });
});

async function createFakeAnalysisServer(options: {
  expectedKey: string;
  depth: number;
}): Promise<{ server: Server; wss: WebSocketServer }> {
  const server = createServer();
  const wss = new WebSocketServer({ server });

  wss.on('connection', (socket) => {
    socket.on('message', (data) => {
      const message = JSON.parse(data.toString()) as Record<string, unknown>;
      if (message.type === 'hello') {
        if (message.userKey !== options.expectedKey && message.accessKey !== options.expectedKey) {
          socket.send(
            JSON.stringify({
              type: 'analysis_error',
              code: 'AUTH_REQUIRED',
              message: 'Unauthorized websocket client',
              retryable: false
            })
          );
          socket.close(1008, 'Unauthorized');
          return;
        }

        socket.send(JSON.stringify({ type: 'analysis_state', active: false }));
        return;
      }

      if (message.type === 'start_analysis') {
        for (let depth = 1; depth <= options.depth; depth += 1) {
          socket.send(
            JSON.stringify({
              type: 'analysis_update',
              fen: message.fen,
              maxDepth: depth,
              elapsedMs: depth * 100,
              nodes: depth * 1000,
              nps: 10000,
              lines: [
                {
                  multipv: 1,
                  depth,
                  scoreCp: 12,
                  pv: ['h2e2'],
                  pvCn: ['炮二平五'],
                  arrows: [],
                  raw: `info depth ${depth}`
                }
              ]
            })
          );
        }
      }
    });
  });

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  return { server, wss };
}

async function serverUrl(server: Server): Promise<string> {
  const address = server.address();
  if (address === null || typeof address === 'string') {
    throw new Error('Expected TCP server address');
  }

  return `ws://127.0.0.1:${address.port}`;
}
