import WebSocket from 'ws';

import { serverMessageSchema, type MultiPv } from '../protocol/messages.js';

export interface WebSocketLoadTestAuth {
  field: 'accessKey' | 'userKey';
  value: string;
}

export interface WebSocketLoadTestOptions {
  url: string;
  auth: WebSocketLoadTestAuth;
  fen: string;
  multipv: MultiPv;
  clients: number;
  targetDepth: number;
  clientTimeoutMs: number;
  staggerMs: number;
}

export interface WebSocketLoadTestClientReport {
  id: number;
  ok: boolean;
  authorized: boolean;
  openedMs?: number;
  firstUpdateMs?: number;
  elapsedMs: number;
  updates: number;
  queued: number;
  maxDepth: number;
  errors: Array<{ code: string; message: string }>;
}

export interface WebSocketLoadTestReport {
  ok: boolean;
  startedAt: string;
  finishedAt: string;
  elapsedMs: number;
  options: Omit<WebSocketLoadTestOptions, 'auth'> & {
    authField: WebSocketLoadTestAuth['field'];
  };
  totals: {
    requestedClients: number;
    completedClients: number;
    failedClients: number;
    totalUpdates: number;
    totalQueued: number;
    maxDepth: number;
    averageFirstUpdateMs: number;
    p95FirstUpdateMs: number;
    errorsByCode: Record<string, number>;
  };
  clients: WebSocketLoadTestClientReport[];
}

export async function runWebSocketLoadTest(
  options: WebSocketLoadTestOptions
): Promise<WebSocketLoadTestReport> {
  const startedAtMs = Date.now();
  const clients = await Promise.all(
    Array.from({ length: options.clients }, async (_, index) => {
      if (options.staggerMs > 0 && index > 0) {
        await sleep(index * options.staggerMs);
      }

      return runClient(index + 1, options);
    })
  );
  const finishedAtMs = Date.now();

  const firstUpdateTimes = clients
    .map((client) => client.firstUpdateMs)
    .filter((value): value is number => value !== undefined)
    .sort((left, right) => left - right);
  const errorsByCode = countErrors(clients);
  const completedClients = clients.filter((client) => client.ok).length;

  return {
    ok: completedClients === options.clients,
    startedAt: new Date(startedAtMs).toISOString(),
    finishedAt: new Date(finishedAtMs).toISOString(),
    elapsedMs: finishedAtMs - startedAtMs,
    options: {
      url: options.url,
      authField: options.auth.field,
      fen: options.fen,
      multipv: options.multipv,
      clients: options.clients,
      targetDepth: options.targetDepth,
      clientTimeoutMs: options.clientTimeoutMs,
      staggerMs: options.staggerMs
    },
    totals: {
      requestedClients: options.clients,
      completedClients,
      failedClients: options.clients - completedClients,
      totalUpdates: clients.reduce((sum, client) => sum + client.updates, 0),
      totalQueued: clients.reduce((sum, client) => sum + client.queued, 0),
      maxDepth: Math.max(0, ...clients.map((client) => client.maxDepth)),
      averageFirstUpdateMs: average(firstUpdateTimes),
      p95FirstUpdateMs: percentile(firstUpdateTimes, 0.95),
      errorsByCode
    },
    clients
  };
}

function runClient(
  id: number,
  options: WebSocketLoadTestOptions
): Promise<WebSocketLoadTestClientReport> {
  const startedAtMs = Date.now();
  const socket = new WebSocket(options.url);
  const report: WebSocketLoadTestClientReport = {
    id,
    ok: false,
    authorized: false,
    elapsedMs: 0,
    updates: 0,
    queued: 0,
    maxDepth: 0,
    errors: []
  };

  return new Promise<WebSocketLoadTestClientReport>((resolve) => {
    let finished = false;
    const timer = setTimeout(() => {
      report.errors.push({
        code: 'TIMEOUT',
        message: `Client ${id} timed out after ${options.clientTimeoutMs}ms`
      });
      finish(false);
    }, options.clientTimeoutMs);

    const finish = (ok: boolean) => {
      if (finished) {
        return;
      }

      finished = true;
      clearTimeout(timer);
      report.ok = ok;
      report.elapsedMs = Date.now() - startedAtMs;

      if (socket.readyState === WebSocket.OPEN) {
        socket.send(JSON.stringify({ type: 'stop_analysis' }));
        socket.close();
      } else if (socket.readyState === WebSocket.CONNECTING) {
        socket.close();
      }

      resolve(report);
    };

    socket.on('open', () => {
      report.openedMs = Date.now() - startedAtMs;
      socket.send(
        JSON.stringify({
          type: 'hello',
          [options.auth.field]: options.auth.value
        })
      );
    });

    socket.on('message', (data) => {
      const parsed = parseServerMessage(data.toString());
      if (!parsed.ok) {
        report.errors.push({ code: 'INVALID_SERVER_MESSAGE', message: parsed.message });
        finish(false);
        return;
      }

      const message = parsed.message;
      switch (message.type) {
        case 'analysis_state':
          if (!report.authorized) {
            report.authorized = true;
            socket.send(
              JSON.stringify({
                type: 'start_analysis',
                fen: options.fen,
                multipv: options.multipv
              })
            );
          }
          break;
        case 'analysis_update':
          report.updates += 1;
          report.maxDepth = Math.max(report.maxDepth, message.maxDepth);
          report.firstUpdateMs ??= Date.now() - startedAtMs;
          if (report.maxDepth >= options.targetDepth) {
            finish(report.authorized && report.updates > 0);
          }
          break;
        case 'analysis_queued':
          report.queued += 1;
          break;
        case 'analysis_error':
          report.errors.push({ code: message.code, message: message.message });
          finish(false);
          break;
      }
    });

    socket.on('error', (error) => {
      report.errors.push({ code: 'SOCKET_ERROR', message: error.message });
      finish(false);
    });

    socket.on('close', (code, reason) => {
      if (!finished) {
        report.errors.push({
          code: 'SOCKET_CLOSED',
          message: `Socket closed before completion: ${code} ${reason.toString()}`
        });
        finish(false);
      }
    });
  });
}

function parseServerMessage(raw: string) {
  try {
    return { ok: true as const, message: serverMessageSchema.parse(JSON.parse(raw)) };
  } catch (error) {
    return {
      ok: false as const,
      message: error instanceof Error ? error.message : 'Invalid server message'
    };
  }
}

function countErrors(clients: WebSocketLoadTestClientReport[]): Record<string, number> {
  const counts: Record<string, number> = {};
  for (const client of clients) {
    for (const error of client.errors) {
      counts[error.code] = (counts[error.code] ?? 0) + 1;
    }
  }

  return counts;
}

function average(values: number[]): number {
  if (values.length === 0) {
    return 0;
  }

  return Math.round(values.reduce((sum, value) => sum + value, 0) / values.length);
}

function percentile(values: number[], ratio: number): number {
  if (values.length === 0) {
    return 0;
  }

  const index = Math.min(values.length - 1, Math.ceil(values.length * ratio) - 1);
  return values[index];
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
