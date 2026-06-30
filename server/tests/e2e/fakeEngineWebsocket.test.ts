import { createServer, type Server } from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';
import WebSocket, { type WebSocketServer } from 'ws';

import type { EngineLease } from '../../src/engine/engineLease.js';
import type { EnginePoolLike, LeaseRequest } from '../../src/engine/enginePool.js';
import type { ServerMessage } from '../../src/protocol/messages.js';
import { WebSocketGateway } from '../../src/gateway/websocketServer.js';
import { SessionManager } from '../../src/sessions/sessionManager.js';
import { UciAdapter } from '../../src/uci/uciAdapter.js';

const testDir = path.dirname(fileURLToPath(import.meta.url));

describe('fake engine websocket e2e', () => {
  let httpServer: Server;
  let wss: WebSocketServer;
  let baseUrl: string;
  let enginePool: FakeEnginePool;
  let sockets: Set<WebSocket>;

  beforeEach(async () => {
    httpServer = createServer();
    enginePool = new FakeEnginePool();
    sockets = new Set();

    const sessionManager = new SessionManager(enginePool, 25);
    wss = new WebSocketGateway({
      accessKey: 'secret-key',
      sessionManager
    }).attach(httpServer);

    baseUrl = await listen(httpServer);
  });

  afterEach(async () => {
    await Promise.all([...sockets].map((socket) => closeSocket(socket)));
    await closeWebSocketServer(wss);
    await closeServer(httpServer);
    await enginePool.dispose();
  });

  test('streams analysis_update messages from websocket through a fake UCI engine', async () => {
    const socket = await connect(baseUrl, sockets);
    const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1';

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await expect(readJson(socket)).resolves.toEqual({
      type: 'analysis_state',
      active: false
    });

    socket.send(JSON.stringify({ type: 'start_analysis', fen, multipv: 2 }));
    await expect(readJson(socket)).resolves.toEqual({
      type: 'analysis_state',
      active: true,
      fen,
      multipv: 2
    });

    const update = await readUntil(socket, isAnalysisUpdate);

    expect(update).toMatchObject({
      type: 'analysis_update',
      fen,
      maxDepth: expect.any(Number),
      elapsedMs: expect.any(Number),
      nodes: expect.any(Number)
    });
    expect(update.lines).toHaveLength(2);
    expect(update.lines[0]).toMatchObject({
      multipv: 1,
      depth: expect.any(Number),
      scoreCp: expect.any(Number),
      pv: ['h2e2', 'h9g7'],
      arrows: [{ from: 'h2', to: 'e2', rank: 1 }]
    });
    expect(update.lines[1]).toMatchObject({
      multipv: 2,
      pv: ['b0c2']
    });
    expect(enginePool.leases).toHaveLength(1);
    const lease = enginePool.leases[0];

    await closeSocket(socket);
    await expect(lease.disposed).resolves.toBeUndefined();
    expect(lease.disposeCalls).toBe(1);
  });
});

class FakeEnginePool implements EnginePoolLike {
  readonly leases: TrackedEngineLease[] = [];

  async lease(request: LeaseRequest): Promise<EngineLease> {
    const adapter = new UciAdapter({
      bin: process.execPath,
      args: [fixturePath()],
      workdir: path.resolve(testDir, '..'),
      evalFile: 'fake.nnue',
      threads: 1,
      hashMb: 16,
      multipv: request.multipv,
      explainMode: request.explainMode,
      readyTimeoutMs: 1000,
      onLine: request.onLine
    });

    try {
      await adapter.start();
      const lease = new TrackedEngineLease(adapter);
      this.leases.push(lease);
      return lease;
    } catch (error) {
      await adapter.dispose();
      throw error;
    }
  }

  async dispose(): Promise<void> {
    await Promise.all(this.leases.map((lease) => lease.dispose()));
    this.leases.length = 0;
  }
}

class TrackedEngineLease implements EngineLease {
  private readonly disposeDeferred = createDeferred<void>();
  disposeCalls = 0;

  constructor(private readonly inner: EngineLease) {}

  get disposed(): Promise<void> {
    return this.disposeDeferred.promise;
  }

  async setPositionAndGo(fen: string): Promise<void> {
    await this.inner.setPositionAndGo(fen);
  }

  async startPonder(fen: string): Promise<void> {
    await this.inner.startPonder(fen);
  }

  async ponderHit(fen: string): Promise<void> {
    await this.inner.ponderHit(fen);
  }

  async stop(): Promise<void> {
    await this.inner.stop();
  }

  async dispose(): Promise<void> {
    this.disposeCalls += 1;

    try {
      await this.inner.dispose();
      this.disposeDeferred.resolve();
    } catch (error) {
      this.disposeDeferred.reject(error);
      throw error;
    }
  }
}

function fixturePath(): string {
  return path.resolve(testDir, '..', 'fixtures', 'fake-pikafish.cjs');
}

async function listen(server: Server): Promise<string> {
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();

  if (address === null || typeof address === 'string') {
    throw new Error('Expected HTTP server to listen on a TCP port');
  }

  return `ws://127.0.0.1:${address.port}`;
}

async function connect(url: string, sockets: Set<WebSocket>): Promise<WebSocket> {
  const socket = new WebSocket(url);
  sockets.add(socket);
  socket.once('close', () => {
    sockets.delete(socket);
  });
  await new Promise<void>((resolve, reject) => {
    const cleanup = () => {
      socket.off('open', onOpen);
      socket.off('error', onError);
    };
    const onOpen = () => {
      cleanup();
      resolve();
    };
    const onError = (error: Error) => {
      cleanup();
      reject(error);
    };

    socket.once('open', onOpen);
    socket.once('error', onError);
  });
  return socket;
}

async function closeSocket(socket: WebSocket): Promise<void> {
  if (socket.readyState === WebSocket.CLOSED) {
    return;
  }

  if (socket.readyState === WebSocket.CLOSING) {
    await waitForCloseWithTerminate(socket, 100);
    return;
  }

  socket.close();
  await waitForCloseWithTerminate(socket, 100);
}

async function readJson(socket: WebSocket): Promise<unknown> {
  const data = await new Promise<WebSocket.RawData>((resolve, reject) => {
    const cleanup = () => {
      clearTimeout(timer);
      socket.off('message', onMessage);
      socket.off('error', onError);
      socket.off('close', onClose);
    };
    const onMessage = (message: WebSocket.RawData) => {
      cleanup();
      resolve(message);
    };
    const onError = (error: Error) => {
      cleanup();
      reject(error);
    };
    const onClose = () => {
      cleanup();
      reject(new Error('WebSocket closed before a message arrived'));
    };
    const timer = setTimeout(() => {
      cleanup();
      reject(new Error('Timed out waiting for a websocket message'));
    }, 2000);

    socket.once('message', onMessage);
    socket.once('error', onError);
    socket.once('close', onClose);
  });

  return JSON.parse(data.toString());
}

async function readUntil<T extends ServerMessage>(
  socket: WebSocket,
  predicate: (message: ServerMessage) => message is T
): Promise<T> {
  const startedAt = Date.now();

  while (Date.now() - startedAt < 2000) {
    const message = await readJson(socket);

    if (isServerMessage(message) && predicate(message)) {
      return message;
    }
  }

  throw new Error('Timed out waiting for matching server message');
}

function isAnalysisUpdate(
  message: ServerMessage
): message is Extract<ServerMessage, { type: 'analysis_update' }> {
  return message.type === 'analysis_update' && message.lines.length > 0;
}

function isServerMessage(message: unknown): message is ServerMessage {
  return typeof message === 'object' && message !== null && 'type' in message;
}

async function waitForClose(socket: WebSocket): Promise<number> {
  if (socket.readyState === WebSocket.CLOSED) {
    return 1000;
  }

  return await new Promise<number>((resolve) => {
    socket.once('close', (code) => resolve(code));
  });
}

async function waitForCloseWithTerminate(socket: WebSocket, timeoutMs: number): Promise<void> {
  if (socket.readyState === WebSocket.CLOSED) {
    return;
  }

  await Promise.race([
    waitForClose(socket).then(() => undefined),
    new Promise<void>((resolve) =>
      setTimeout(() => {
        if (socket.readyState !== WebSocket.CLOSED) {
          socket.terminate();
        }
        resolve();
      }, timeoutMs)
    )
  ]);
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

function createDeferred<T>() {
  let resolve: (value: T | PromiseLike<T>) => void = () => {};
  let reject: (reason?: unknown) => void = () => {};
  const promise = new Promise<T>((innerResolve, innerReject) => {
    resolve = innerResolve;
    reject = innerReject;
  });

  return { promise, resolve, reject };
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
