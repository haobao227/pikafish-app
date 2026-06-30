import { createServer, type Server } from 'node:http';

import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest';
import WebSocket, { type WebSocketServer } from 'ws';

import type { MultiPv, ServerMessage } from '../../src/protocol/messages.js';
import { WebSocketGateway } from '../../src/gateway/websocketServer.js';
import { ServerRuntimeState } from '../../src/runtime/serverRuntimeState.js';

describe('WebSocketGateway', () => {
  let httpServer: Server;
  let wss: WebSocketServer;
  let baseUrl: string;
  let manager: FakeSessionManager;
  let runtimeState: ServerRuntimeState;
  let sockets: Set<WebSocket>;

  beforeEach(async () => {
    httpServer = createServer();
    manager = new FakeSessionManager();
    runtimeState = new ServerRuntimeState();
    sockets = new Set();

    wss = new WebSocketGateway({
      accessKey: 'secret-key',
      sessionManager: manager,
      runtimeState,
      maxConnections: 8,
      rateLimit: { maxMessages: 20, windowMs: 1000 }
    }).attach(httpServer);

    baseUrl = await listen(httpServer);
  });

  afterEach(async () => {
    await Promise.all([...sockets].map((socket) => closeSocket(socket)));
    await closeWebSocketServer(wss);
    await closeServer(httpServer);
  });

  test('sends idle state after valid hello', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));

    await expect(readJson(socket)).resolves.toEqual({
      type: 'analysis_state',
      active: false
    });

    await closeSocket(socket);
  });

  test('starts analysis through the session and forwards session messages', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 2 }));

    await expect(readJson(socket)).resolves.toEqual({
      type: 'analysis_state',
      active: true,
      fen: 'fen-a',
      multipv: 2
    });
    expect(manager.sessions[0]?.starts).toEqual([{ fen: 'fen-a', multipv: 2 }]);

    await closeSocket(socket);
  });

  test('processes session commands in received order', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);

    const startDeferred = createDeferred<void>();
    const session = manager.sessions[0];
    if (session === undefined) {
      throw new Error('Expected session to be created on connect');
    }
    session.nextStartPromise = startDeferred.promise;

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 1 }));
    socket.send(JSON.stringify({ type: 'update_position', fen: 'fen-b' }));

    await expectEventually(() => {
      expect(session.starts).toEqual([{ fen: 'fen-a', multipv: 1 }]);
    });
    expect(session.updates).toEqual([]);

    startDeferred.resolve();

    await expectEventually(() => {
      expect(session.updates).toEqual(['fen-b']);
    });

    await closeSocket(socket);
  });

  test('forwards ponder lifecycle commands through the session queue', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);

    const session = manager.sessions[0];
    if (session === undefined) {
      throw new Error('Expected session to be created on connect');
    }

    socket.send(JSON.stringify({ type: 'start_ponder', fen: 'fen-a', multipv: 2 }));
    socket.send(JSON.stringify({ type: 'ponderhit', fen: 'fen-b' }));
    socket.send(JSON.stringify({ type: 'stop_ponder' }));

    await expectEventually(() => {
      expect(session.ponders).toEqual([{ fen: 'fen-a', multipv: 2 }]);
      expect(session.ponderHits).toEqual(['fen-b']);
      expect(session.stopPonder).toHaveBeenCalledTimes(1);
    });

    await closeSocket(socket);
  });


  test('rejects an incorrect access key and closes the socket', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'wrong-key' }));

    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      code: 'AUTH_REQUIRED',
      retryable: false,
      message: '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置'
    });
    await expect(waitForClose(socket)).resolves.toBeGreaterThanOrEqual(1000);
  });

  test('rejects commands before authorization and closes the socket', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 1 }));

    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      code: 'AUTH_REQUIRED',
      retryable: false,
      message: '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置'
    });
    await expect(waitForClose(socket)).resolves.toBeGreaterThanOrEqual(1000);
    expect(manager.sessions[0]?.starts).toEqual([]);
  });

  test('reports invalid JSON and schema errors without closing the socket', async () => {
    const socket = await connect(baseUrl, sockets);

    socket.send('not json');
    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      code: 'INVALID_JSON',
      retryable: false,
      message: expect.stringMatching(/json/i)
    });

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 9 }));
    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      code: 'INVALID_MESSAGE',
      retryable: false,
      message: expect.stringMatching(/invalid client message/i)
    });

    expect(socket.readyState).toBe(WebSocket.OPEN);
    await closeSocket(socket);
  });

  test('disposes the session when the socket closes', async () => {
    const socket = await connect(baseUrl, sockets);

    await closeSocket(socket);

    await expectEventually(() => {
      expect(manager.sessions[0]?.dispose).toHaveBeenCalledTimes(1);
    });
  });

  test('tracks connection and session status snapshots', async () => {
    const socket = await connect(baseUrl, sockets);

    expect(runtimeState.snapshot()).toMatchObject({
      connections: {
        active: 1,
        totalAccepted: 1,
        authorized: 0
      },
      sessions: [
        {
          authorized: false,
          active: false
        }
      ]
    });

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 3 }));
    await readJson(socket);

    expect(runtimeState.snapshot()).toMatchObject({
      connections: {
        active: 1,
        authorized: 1
      },
      sessions: [
        {
          authorized: true,
          active: true,
          currentFen: 'fen-a',
          multipv: 3
        }
      ]
    });

    await closeSocket(socket);

    await expectEventually(() => {
      expect(runtimeState.snapshot()).toMatchObject({
        connections: {
          active: 0,
          authorized: 0
        },
        sessions: []
      });
    });
  });

  test('rejects websocket connections above the configured maximum', async () => {
    await closeWebSocketServer(wss);
    runtimeState = new ServerRuntimeState();
    manager = new FakeSessionManager();
    wss = new WebSocketGateway({
      accessKey: 'secret-key',
      sessionManager: manager,
      runtimeState,
      maxConnections: 1,
      rateLimit: { maxMessages: 20, windowMs: 1000 }
    }).attach(httpServer);

    const first = await connect(baseUrl, sockets);
    const second = new WebSocket(baseUrl);
    sockets.add(second);
    second.once('close', () => {
      sockets.delete(second);
    });
    const busyMessage = readJson(second);
    await waitForOpen(second);

    await expect(busyMessage).resolves.toMatchObject({
      type: 'analysis_error',
      code: 'SERVER_BUSY',
      retryable: true,
      message: expect.stringMatching(/server is busy/i)
    });
    await expect(waitForClose(second)).resolves.toBe(1013);
    expect(manager.sessions).toHaveLength(1);
    expect(runtimeState.snapshot().connections.rejectedCapacity).toBe(1);

    await closeSocket(first);
  });

  test('rate limits noisy websocket clients', async () => {
    await closeWebSocketServer(wss);
    runtimeState = new ServerRuntimeState();
    manager = new FakeSessionManager();
    wss = new WebSocketGateway({
      accessKey: 'secret-key',
      sessionManager: manager,
      runtimeState,
      maxConnections: 8,
      rateLimit: { maxMessages: 2, windowMs: 10_000 }
    }).attach(httpServer);

    const socket = await connect(baseUrl, sockets);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);
    socket.send(JSON.stringify({ type: 'stop_analysis' }));
    socket.send(JSON.stringify({ type: 'stop_analysis' }));

    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      code: 'RATE_LIMITED',
      retryable: true,
      message: expect.stringMatching(/rate limit/i)
    });
    await expect(waitForClose(socket)).resolves.toBe(1008);
    expect(runtimeState.snapshot().connections.rateLimited).toBe(1);
  });
});

class FakeSessionManager {
  readonly sessions: FakeSession[] = [];

  create(send: (message: ServerMessage) => void): FakeSession {
    const session = new FakeSession(send);
    this.sessions.push(session);
    return session;
  }
}

class FakeSession {
  readonly starts: Array<{ fen: string; multipv: MultiPv }> = [];
  readonly ponders: Array<{ fen: string; multipv: MultiPv }> = [];
  readonly ponderHits: string[] = [];
  readonly updates: string[] = [];
  nextStartPromise: Promise<void> | undefined;
  stop = vi.fn(async () => {});
  stopPonder = vi.fn(async () => {});
  dispose = vi.fn(async () => {});

  constructor(private readonly send: (message: ServerMessage) => void) {}

  async start(fen: string, multipv: MultiPv): Promise<void> {
    this.starts.push({ fen, multipv });
    if (this.nextStartPromise !== undefined) {
      await this.nextStartPromise;
      this.nextStartPromise = undefined;
    }
    this.send({ type: 'analysis_state', active: true, fen, multipv });
  }

  async updatePosition(fen: string): Promise<void> {
    this.updates.push(fen);
  }

  async startPonder(fen: string, multipv: MultiPv): Promise<void> {
    this.ponders.push({ fen, multipv });
  }

  async ponderHit(fen: string): Promise<void> {
    this.ponderHits.push(fen);
  }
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
  await waitForOpen(socket);
  return socket;
}

async function waitForOpen(socket: WebSocket): Promise<void> {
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
    socket.once('message', resolve);
    socket.once('error', reject);
  });

  return JSON.parse(data.toString());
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

function createDeferred<T>() {
  let resolve: (value: T | PromiseLike<T>) => void = () => {};
  let reject: (reason?: unknown) => void = () => {};
  const promise = new Promise<T>((innerResolve, innerReject) => {
    resolve = innerResolve;
    reject = innerReject;
  });

  return { promise, resolve, reject };
}

async function expectEventually(assertion: () => void): Promise<void> {
  const startedAt = Date.now();
  let lastError: unknown;

  while (Date.now() - startedAt < 1000) {
    try {
      assertion();
      return;
    } catch (error) {
      lastError = error;
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
  }

  throw lastError;
}
