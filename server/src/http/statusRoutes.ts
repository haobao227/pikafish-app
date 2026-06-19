import type { IncomingMessage, ServerResponse } from 'node:http';

import type { AccessKeyService } from '../auth/accessKeyService.js';
import { authenticateRequest } from '../auth/requestAuth.js';
import type { EnginePoolLike } from '../engine/enginePool.js';
import { renderPrometheusMetrics, type MonitoringSnapshot } from '../monitoring/metrics.js';
import type { ServerRuntimeState } from '../runtime/serverRuntimeState.js';
import { writeJson, writeText } from './httpResponse.js';

export interface StatusRequestHandlerOptions {
  accessKey: string;
  accessKeyService?: Pick<AccessKeyService, 'legacyIdentity' | 'validateSecret'>;
  runtimeState: ServerRuntimeState;
  enginePool?: Pick<EnginePoolLike, 'snapshot'>;
  now?: () => number;
}

export function createStatusRequestHandler(options: StatusRequestHandlerOptions) {
  const now = options.now ?? (() => Date.now());

  return async (request: IncomingMessage, response: ServerResponse): Promise<void> => {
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
      const auth = await authenticateStatusRequest(request, options);
      if (!auth.ok) {
        writeJson(response, auth.statusCode, {
          ok: false,
          code: auth.code,
          message: auth.message
        });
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

async function authenticateStatusRequest(
  request: IncomingMessage,
  options: StatusRequestHandlerOptions
) {
  if (options.accessKeyService !== undefined) {
    return authenticateRequest({
      headers: request.headers,
      legacyAccessKey: options.accessKey,
      accessKeyService: options.accessKeyService
    });
  }

  if (request.headers['x-access-key'] !== options.accessKey) {
    return { ok: false as const, statusCode: 401 as const, code: 'UNAUTHORIZED', message: 'Unauthorized' };
  }

  return { ok: true as const };
}

function statusSnapshot(options: StatusRequestHandlerOptions, nowMs: number): MonitoringSnapshot {
  return {
    ...options.runtimeState.snapshot(nowMs),
    ...(options.enginePool?.snapshot === undefined ? {} : { engine: options.enginePool.snapshot() })
  };
}
