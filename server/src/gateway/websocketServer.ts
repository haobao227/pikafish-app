import type { Server as HttpServer } from 'node:http';

import WebSocket, { WebSocketServer } from 'ws';

import type { AccessKeyService } from '../auth/accessKeyService.js';
import { analysisErrorMessage, type MultiPv, type ServerMessage } from '../protocol/messages.js';
import { parseClientMessage } from '../protocol/validate.js';
import { FixedWindowRateLimiter, type RateLimitOptions } from './rateLimiter.js';
import { ServerRuntimeState, type RuntimeConnectionHandle } from '../runtime/serverRuntimeState.js';
import { logger } from '../utils/logger.js';

interface GatewaySession {
  start(fen: string, multipv: MultiPv): Promise<void> | void;
  updatePosition(fen: string): Promise<void> | void;
  stop(): Promise<void> | void;
  startPonder(fen: string, multipv: MultiPv): Promise<void> | void;
  ponderHit(fen: string): Promise<void> | void;
  stopPonder(): Promise<void> | void;
  dispose(): Promise<void> | void;
}

interface GatewaySessionManager {
  create(send: (message: ServerMessage) => void): GatewaySession;
}

export interface WebSocketGatewayOptions {
  accessKey: string;
  accessKeyService?: Pick<AccessKeyService, 'legacyIdentity' | 'validateSecret' | 'hasEntitlement'>;
  sessionManager: GatewaySessionManager;
  runtimeState?: ServerRuntimeState;
  maxConnections?: number;
  rateLimit?: RateLimitOptions;
}

export class WebSocketGateway {
  private wss: WebSocketServer | undefined;
  private readonly runtimeState: ServerRuntimeState;
  private readonly maxConnections: number;
  private readonly rateLimit: RateLimitOptions;

  constructor(private readonly options: WebSocketGatewayOptions) {
    this.runtimeState = options.runtimeState ?? new ServerRuntimeState();
    this.maxConnections = options.maxConnections ?? Number.POSITIVE_INFINITY;
    this.rateLimit = options.rateLimit ?? { maxMessages: 120, windowMs: 10_000 };
  }

  attach(server: HttpServer): WebSocketServer {
    const wss = new WebSocketServer({ server });
    this.wss = wss;

    wss.on('connection', (socket) => this.handleConnection(socket));

    return wss;
  }

  private handleConnection(socket: WebSocket): void {
    if (this.runtimeState.activeConnections >= this.maxConnections) {
      this.runtimeState.recordCapacityRejection();
      logger.warn('WebSocket connection rejected because capacity is full', {
        activeConnections: this.runtimeState.activeConnections,
        maxConnections: this.maxConnections
      });
      send(
        socket,
        analysisErrorMessage('SERVER_BUSY', 'Server is busy; please retry later', true, {
          activeConnections: this.runtimeState.activeConnections,
          maxConnections: this.maxConnections
        })
      );
      socket.close(1013, 'Server busy');
      return;
    }

    let authorized = false;
    let messageQueue = Promise.resolve();
    const runtimeConnection = this.runtimeState.openConnection();
    const rateLimiter = new FixedWindowRateLimiter(this.rateLimit);
    const session = this.options.sessionManager.create((message) => send(socket, message));
    logger.info('WebSocket connection accepted', {
      activeConnections: this.runtimeState.activeConnections
    });

    socket.on('message', (data) => {
      if (!rateLimiter.accept()) {
        this.runtimeState.recordRateLimit();
        logger.warn('WebSocket client exceeded message rate limit', {
          maxMessages: this.rateLimit.maxMessages,
          windowMs: this.rateLimit.windowMs
        });
        send(
          socket,
          analysisErrorMessage('RATE_LIMITED', 'WebSocket rate limit exceeded', true, {
            maxMessages: this.rateLimit.maxMessages,
            windowMs: this.rateLimit.windowMs
          })
        );
        socket.close(1008, 'Rate limit exceeded');
        return;
      }

      runtimeConnection.markMessage();
      messageQueue = messageQueue
        .then(() =>
          this.handleMessage(socket, session, runtimeConnection, data, {
            isAuthorized: () => authorized,
            authorize: () => {
              authorized = true;
              runtimeConnection.authorize();
            }
          })
        )
        .catch((error) => {
          logger.warn('WebSocket message handling failed', { error });
          send(
            socket,
            analysisErrorMessage(
              'INTERNAL_ERROR',
              error instanceof Error ? error.message : 'WebSocket message handling failed',
              true
            )
          );
        });
    });

    socket.on('close', () => {
      runtimeConnection.close();
      logger.info('WebSocket connection closed', {
        activeConnections: this.runtimeState.activeConnections
      });
      void this.disposeSession(session);
    });
  }

  private async handleMessage(
    socket: WebSocket,
    session: GatewaySession,
    runtimeConnection: RuntimeConnectionHandle,
    data: WebSocket.RawData,
    auth: { isAuthorized(): boolean; authorize(): void }
  ): Promise<void> {
    const parsed = parseJson(data);

    if (!parsed.ok) {
      send(socket, analysisErrorMessage('INVALID_JSON', parsed.message, false));
      return;
    }

    let message;
    try {
      message = parseClientMessage(parsed.value);
    } catch (error) {
      send(
        socket,
        analysisErrorMessage(
          'INVALID_MESSAGE',
          error instanceof Error ? error.message : 'Invalid client message',
          false
        )
      );
      return;
    }

    if (!auth.isAuthorized()) {
      if (message.type !== 'hello' || !(await this.isAuthorizedHello(message))) {
        this.runtimeState.recordUnauthorizedRejection();
        logger.warn('WebSocket authorization failed');
        sendUnauthorizedAndClose(socket);
        return;
      }

      auth.authorize();
      logger.info('WebSocket client authorized');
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
          runtimeConnection.markActive(message.fen, message.multipv);
          break;
        case 'update_position':
          await session.updatePosition(message.fen);
          runtimeConnection.markPosition(message.fen);
          break;
        case 'stop_analysis':
          await session.stop();
          runtimeConnection.markIdle();
          break;
        case 'start_ponder':
          await session.startPonder(message.fen, message.multipv);
          runtimeConnection.markActive(message.fen, message.multipv);
          break;
        case 'ponderhit':
          await session.ponderHit(message.fen);
          runtimeConnection.markPosition(message.fen);
          break;
        case 'stop_ponder':
          await session.stopPonder();
          runtimeConnection.markIdle();
          break;
      }
    } catch (error) {
      send(
        socket,
        analysisErrorMessage(
          'SESSION_FAILED',
          error instanceof Error ? error.message : 'Analysis session failed',
          true
        )
      );
    }
  }

  private async disposeSession(session: GatewaySession): Promise<void> {
    try {
      await session.dispose();
    } catch (error) {
      logger.warn('WebSocket session disposal failed', { error });
    }
  }

  private async isAuthorizedHello(message: { accessKey?: string; userKey?: string }): Promise<boolean> {
    if (message.accessKey === this.options.accessKey) {
      return true;
    }

    const accessKeyService = this.options.accessKeyService;
    if (accessKeyService === undefined) {
      return false;
    }

    const validation = await accessKeyService.validateSecret(
      message.userKey ?? message.accessKey ?? ''
    );
    if (!validation.ok) {
      return false;
    }

    return accessKeyService.hasEntitlement(validation.identity, 'online_engine');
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
  send(
    socket,
    analysisErrorMessage(
      'AUTH_REQUIRED',
      '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置',
      false
    )
  );
  socket.close(1008, 'Unauthorized');
}
