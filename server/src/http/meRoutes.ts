import type { IncomingMessage, ServerResponse } from 'node:http';

import type { AccessKeyService } from '../auth/accessKeyService.js';
import { authenticateRequest } from '../auth/requestAuth.js';
import { writeJson } from './httpResponse.js';

export interface MeRequestHandlerOptions {
  legacyAccessKey: string;
  accessKeyService: AccessKeyService;
}
export function createMeRequestHandler(options: MeRequestHandlerOptions) {
  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (url.pathname !== '/api/me') {
      return false;
    }

    if (request.method !== 'GET') {
      writeJson(response, 405, {
        ok: false,
        code: 'METHOD_NOT_ALLOWED',
        message: 'Method not allowed'
      });
      return true;
    }

    const auth = await authenticateRequest({
      headers: request.headers,
      legacyAccessKey: options.legacyAccessKey,
      accessKeyService: options.accessKeyService
    });
    if (!auth.ok) {
      writeJson(response, auth.statusCode, {
        ok: false,
        code: auth.code,
        message: auth.message
      });
      return true;
    }

    writeJson(response, 200, { ok: true, identity: auth.identity });
    return true;
  };
}
