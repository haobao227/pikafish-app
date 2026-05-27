import type { IncomingMessage, ServerResponse } from 'node:http';

import type { EnginePoolLike } from '../engine/enginePool.js';
import { renderPrometheusMetrics, type MonitoringSnapshot } from '../monitoring/metrics.js';
import type { ServerRuntimeState } from '../runtime/serverRuntimeState.js';

export interface StatusRequestHandlerOptions {
  accessKey: string;
  runtimeState: ServerRuntimeState;
  enginePool?: Pick<EnginePoolLike, 'snapshot'>;
  now?: () => number;
}

export function createStatusRequestHandler(options: StatusRequestHandlerOptions) {
  const now = options.now ?? (() => Date.now());

  return (request: IncomingMessage, response: ServerResponse): void => {
    const url = new URL(request.url ?? '/', 'http://localhost');

    if (request.method !== 'GET') {
      writeJson(response, 405, { ok: false, message: 'Method not allowed' });
      return;
    }

    if (url.pathname === '/healthz') {
      writeJson(response, 200, { ok: true, status: 'ok' });
      return;
    }

    if (url.pathname === '/status') {
      if (request.headers['x-access-key'] !== options.accessKey) {
        writeJson(response, 401, { ok: false, message: 'Unauthorized' });
        return;
      }

      const nowMs = now();
      writeJson(response, 200, {
        ok: true,
        status: 'ok',
        serverTimeMs: nowMs,
        ...statusSnapshot(options, nowMs)
      });
      return;
    }

    if (url.pathname === '/metrics') {
      if (request.headers['x-access-key'] !== options.accessKey) {
        writeJson(response, 401, { ok: false, message: 'Unauthorized' });
        return;
      }

      writeText(response, 200, renderPrometheusMetrics(statusSnapshot(options, now())));
      return;
    }

    writeJson(response, 404, { ok: false, message: 'Not found' });
  };
}

function statusSnapshot(options: StatusRequestHandlerOptions, nowMs: number): MonitoringSnapshot {
  return {
    ...options.runtimeState.snapshot(nowMs),
    ...(options.enginePool?.snapshot === undefined ? {} : { engine: options.enginePool.snapshot() })
  };
}

function writeJson(response: ServerResponse, statusCode: number, body: unknown): void {
  response.writeHead(statusCode, { 'content-type': 'application/json; charset=utf-8' });
  response.end(JSON.stringify(body));
}

function writeText(response: ServerResponse, statusCode: number, body: string): void {
  response.writeHead(statusCode, {
    'content-type': 'text/plain; version=0.0.4; charset=utf-8'
  });
  response.end(body);
}
