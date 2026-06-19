import type { IncomingHttpHeaders } from 'node:http';

import type { AccessIdentity, AccessKeyService } from './accessKeyService.js';

export interface RequestAuthOptions {
  headers: IncomingHttpHeaders;
  legacyAccessKey: string;
  accessKeyService: Pick<AccessKeyService, 'legacyIdentity' | 'validateSecret'>;
}

export type RequestAuthResult =
  | { ok: true; identity: AccessIdentity }
  | { ok: false; statusCode: 401 | 403; code: string; message: string };

export async function authenticateRequest(options: RequestAuthOptions): Promise<RequestAuthResult> {
  if (readHeader(options.headers, 'x-access-key') === options.legacyAccessKey) {
    return { ok: true, identity: options.accessKeyService.legacyIdentity() };
  }

  const userKey = readHeader(options.headers, 'x-user-key') || readHeader(options.headers, 'x-access-key');
  const validation = await options.accessKeyService.validateSecret(userKey);
  if (validation.ok) {
    return { ok: true, identity: validation.identity };
  }

  return {
    ok: false,
    statusCode: validation.code === 'KEY_DISABLED' || validation.code === 'KEY_EXPIRED' ? 403 : 401,
    code: validation.code,
    message: validation.message
  };
}

function readHeader(headers: IncomingHttpHeaders, name: string): string {
  const value = headers[name.toLowerCase()];
  if (Array.isArray(value)) {
    return value[0] ?? '';
  }
  return value ?? '';
}
