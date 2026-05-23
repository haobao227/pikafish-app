import { createServer, type Server } from 'node:http';

import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest';
import WebSocket from 'ws';

import type { MultiPv, ServerMessage } from '../../src/protocol/messages.js';
import { WebSocketGateway } from '../../src/gateway/websocketServer.js';

describe('WebSocketGateway', () => {
  let httpServer: Server;
  let baseUrl: string;
  let manager: FakeSessionManager;

  beforeEach(async () => {
    httpServer = createServer();
    manager = new FakeSessionManager();

    new WebSocketGateway({
      accessKey: 'secret-key',
      sessionManager: manager
    }).attach(httpServer);

    baseUrl = await listen(httpServer);
  });

  afterEach(async () => {
    await closeServer(httpServer);
  });

  test('sends idle state after valid hello', async () => {
    const socket = await connect(baseUrl);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));

    await expect(readJson(socket)).resolves.toEqual({
      type: 'analysis_state',
      active: false
    });

    socket.close();
  });

  test('starts analysis through the session and forwards session messages', async () => {
    const socket = await connect(baseUrl);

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

    socket.close();
  });

  test('rejects an incorrect access key and closes the socket', async () => {
    const socket = await connect(baseUrl);

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'wrong-key' }));

    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      message: expect.stringMatching(/unauthorized/i)
    });
    await expect(waitForClose(socket)).resolves.toBeGreaterThanOrEqual(1000);
  });

  test('rejects commands before authorization and closes the socket', async () => {
    const socket = await connect(baseUrl);

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 1 }));

    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      message: expect.stringMatching(/unauthorized/i)
    });
    await expect(waitForClose(socket)).resolves.toBeGreaterThanOrEqual(1000);
    expect(manager.sessions[0]?.starts).toEqual([]);
  });

  test('reports invalid JSON and schema errors without closing the socket', async () => {
    const socket = await connect(baseUrl);

    socket.send('not json');
    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      message: expect.stringMatching(/json/i)
    });

    socket.send(JSON.stringify({ type: 'hello', accessKey: 'secret-key' }));
    await readJson(socket);

    socket.send(JSON.stringify({ type: 'start_analysis', fen: 'fen-a', multipv: 9 }));
    await expect(readJson(socket)).resolves.toMatchObject({
      type: 'analysis_error',
      message: expect.stringMatching(/invalid client message/i)
    });

    expect(socket.readyState).toBe(WebSocket.OPEN);
    socket.close();
  });

  test('disposes the session when the socket closes', async () => {
    const socket = await connect(baseUrl);

    socket.close();
    await waitForClose(socket);

    await expectEventually(() => {
      expect(manager.sessions[0]?.dispose).toHaveBeenCalledTimes(1);
    });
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
  readonly updates: string[] = [];
  stop = vi.fn(async () => {});
  dispose = vi.fn(async () => {});

  constructor(private readonly send: (message: ServerMessage) => void) {}

  async start(fen: string, multipv: MultiPv): Promise<void> {
    this.starts.push({ fen, multipv });
    this.send({ type: 'analysis_state', active: true, fen, multipv });
  }

  async updatePosition(fen: string): Promise<void> {
    this.updates.push(fen);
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

async function connect(url: string): Promise<WebSocket> {
  const socket = new WebSocket(url);
  await new Promise<void>((resolve, reject) => {
    socket.once('open', resolve);
    socket.once('error', reject);
  });
  return socket;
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
