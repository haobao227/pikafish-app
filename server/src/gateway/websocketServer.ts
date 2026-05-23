import type { Server as HttpServer } from 'node:http';

import WebSocket, { WebSocketServer } from 'ws';

import type { MultiPv, ServerMessage } from '../protocol/messages.js';
import { parseClientMessage } from '../protocol/validate.js';
import { logger } from '../utils/logger.js';

interface GatewaySession {
  start(fen: string, multipv: MultiPv): Promise<void> | void;
  updatePosition(fen: string): Promise<void> | void;
  stop(): Promise<void> | void;
  dispose(): Promise<void> | void;
}

interface GatewaySessionManager {
  create(send: (message: ServerMessage) => void): GatewaySession;
}

export interface WebSocketGatewayOptions {
  accessKey: string;
  sessionManager: GatewaySessionManager;
}

export class WebSocketGateway {
  private wss: WebSocketServer | undefined;

  constructor(private readonly options: WebSocketGatewayOptions) {}

  attach(server: HttpServer): WebSocketServer {
    const wss = new WebSocketServer({ server });
    this.wss = wss;

    wss.on('connection', (socket) => this.handleConnection(socket));

    return wss;
  }

  private handleConnection(socket: WebSocket): void {
    let authorized = false;
    let messageQueue = Promise.resolve();
    const session = this.options.sessionManager.create((message) => send(socket, message));

    socket.on('message', (data) => {
      messageQueue = messageQueue
        .then(() =>
          this.handleMessage(socket, session, data, {
            isAuthorized: () => authorized,
            authorize: () => {
              authorized = true;
            }
          })
        )
        .catch((error) => {
          logger.warn('WebSocket message handling failed', { error });
          send(socket, {
            type: 'analysis_error',
            message: error instanceof Error ? error.message : 'WebSocket message handling failed'
          });
        });
    });

    socket.on('close', () => {
      void this.disposeSession(session);
    });
  }

  private async handleMessage(
    socket: WebSocket,
    session: GatewaySession,
    data: WebSocket.RawData,
    auth: { isAuthorized(): boolean; authorize(): void }
  ): Promise<void> {
    const parsed = parseJson(data);

    if (!parsed.ok) {
      send(socket, { type: 'analysis_error', message: parsed.message });
      return;
    }

    let message;
    try {
      message = parseClientMessage(parsed.value);
    } catch (error) {
      send(socket, {
        type: 'analysis_error',
        message: error instanceof Error ? error.message : 'Invalid client message'
      });
      return;
    }

    if (!auth.isAuthorized()) {
      if (message.type !== 'hello' || message.accessKey !== this.options.accessKey) {
        sendUnauthorizedAndClose(socket);
        return;
      }

      auth.authorize();
      send(socket, { type: 'analysis_state', active: false });
      return;
    }

    try {
      switch (message.type) {
        case 'hello':
          send(socket, { type: 'analysis_state', active: false });
          break;
        case 'start_analysis':
          await session.start(message.fen, message.multipv);
          break;
        case 'update_position':
          await session.updatePosition(message.fen);
          break;
        case 'stop_analysis':
          await session.stop();
          break;
      }
    } catch (error) {
      send(socket, {
        type: 'analysis_error',
        message: error instanceof Error ? error.message : 'Analysis session failed'
      });
    }
  }

  private async disposeSession(session: GatewaySession): Promise<void> {
    try {
      await session.dispose();
    } catch (error) {
      logger.warn('WebSocket session disposal failed', { error });
    }
  }
}

export function send(socket: WebSocket, message: ServerMessage): void {
  if (socket.readyState === WebSocket.OPEN) {
    socket.send(JSON.stringify(message));
  }
}

function parseJson(data: WebSocket.RawData): { ok: true; value: unknown } | { ok: false; message: string } {
  try {
    return { ok: true, value: JSON.parse(data.toString()) };
  } catch {
    return { ok: false, message: 'Invalid JSON message' };
  }
}

function sendUnauthorizedAndClose(socket: WebSocket): void {
  send(socket, { type: 'analysis_error', message: 'Unauthorized websocket client' });
  socket.close(1008, 'Unauthorized');
}
