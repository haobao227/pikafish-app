import type { ServerResponse } from 'node:http';

import { writeJson } from '../http/httpResponse.js';

export interface AdminErrorBody {
  ok: false;
  code: string;
  message: string;
  details?: unknown;
}

export function writeAdminOk(
  response: ServerResponse,
  body: Record<string, unknown> = {}
): void {
  writeJson(response, 200, { ok: true, ...body });
}

export function writeAdminError(
  response: ServerResponse,
  statusCode: number,
  code: string,
  message: string,
  details?: unknown
): void {
  const body: AdminErrorBody = { ok: false, code, message };

  if (details !== undefined) {
    body.details = details;
  }

  writeJson(response, statusCode, body);
}
