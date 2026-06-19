import type { IncomingMessage, ServerResponse } from 'node:http';

import { z } from 'zod';

import { readAdminJsonBody } from '../adminBody.js';
import { writeAdminOk } from '../adminResponse.js';
import type { AccessKeyAdminService } from './accessKeyAdminService.js';

const createAccessKeySchema = z.object({
  label: z.string().min(1),
  entitlements: z.array(z.string().min(1)).default([]),
  expiresAt: z.string().min(1).nullable().default(null),
  note: z.string().default('')
});

const updateAccessKeySchema = z.object({
  label: z.string().min(1).optional(),
  status: z.enum(['active', 'disabled']).optional(),
  entitlements: z.array(z.string().min(1)).optional(),
  expiresAt: z.string().min(1).nullable().optional(),
  note: z.string().optional()
});

export function createAccessKeyAdminRequestHandler(service: AccessKeyAdminService) {
  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (!url.pathname.startsWith('/api/admin/access-keys')) {
      return false;
    }

    if (request.method === 'GET' && url.pathname === '/api/admin/access-keys') {
      writeAdminOk(response, {
        keys: await service.listKeys(),
        entitlements: service.listEntitlements()
      });
      return true;
    }

    if (request.method === 'POST' && url.pathname === '/api/admin/access-keys') {
      const input = createAccessKeySchema.parse(await readAdminJsonBody(request));
      const created = await service.createKey(input);
      writeAdminOk(response, { key: created.key, secret: created.secret });
      return true;
    }

    const keyMatch = url.pathname.match(/^\/api\/admin\/access-keys\/([^/]+)$/);
    if (keyMatch) {
      const keyId = decodeURIComponent(keyMatch[1]);

      if (request.method === 'PATCH') {
        const input = updateAccessKeySchema.parse(await readAdminJsonBody(request));
        writeAdminOk(response, { key: await service.updateKey(keyId, input) });
        return true;
      }

      if (request.method === 'DELETE') {
        await service.deleteKey(keyId);
        writeAdminOk(response);
        return true;
      }

      writeAccessKeyMethodNotAllowed(response);
      return true;
    }

    return false;
  };
}

function writeAccessKeyMethodNotAllowed(response: ServerResponse): void {
  response.writeHead(405, { 'content-type': 'application/json; charset=utf-8' });
  response.end(
    JSON.stringify({
      ok: false,
      code: 'ADMIN_METHOD_NOT_ALLOWED',
      message: '请求方法不支持'
    })
  );
}
