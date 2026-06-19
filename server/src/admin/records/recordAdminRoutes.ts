import type { IncomingMessage, ServerResponse } from 'node:http';

import { z } from 'zod';

import { readAdminJsonBody } from '../adminBody.js';
import { writeAdminOk } from '../adminResponse.js';
import { RecordAdminService } from './recordAdminService.js';

const createCategorySchema = z.object({
  title: z.string().min(1),
  sourceDir: z.string().min(1),
  sortOrder: z.number().int(),
  accessTier: z.string().min(1).default('free'),
  entitlementKey: z.string().min(1).nullable().default(null),
  locked: z.boolean().default(false),
  published: z.boolean().default(true)
});

const updateCategorySchema = createCategorySchema.partial();

const uploadSchema = z.object({
  fileName: z.string().min(1),
  contentBase64: z.string().min(1)
});

const updateSourceSchema = z.object({
  title: z.string().optional(),
  sortOrder: z.number().int().optional(),
  published: z.boolean().optional()
});

export function createRecordAdminRequestHandler(service: RecordAdminService) {
  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (!url.pathname.startsWith('/api/admin/records/')) {
      return false;
    }

    if (request.method === 'GET' && url.pathname === '/api/admin/records/categories') {
      writeAdminOk(response, { categories: await service.listCategories() });
      return true;
    }

    if (request.method === 'POST' && url.pathname === '/api/admin/records/categories') {
      const input = createCategorySchema.parse(await readAdminJsonBody(request));
      writeAdminOk(response, { category: await service.createCategory(input) });
      return true;
    }

    const categoryMatch = url.pathname.match(/^\/api\/admin\/records\/categories\/([^/]+)$/);
    if (categoryMatch) {
      const categoryId = decodeURIComponent(categoryMatch[1]);

      if (request.method === 'PATCH') {
        const input = updateCategorySchema.parse(await readAdminJsonBody(request));
        writeAdminOk(response, { category: await service.updateCategory(categoryId, input) });
        return true;
      }

      if (request.method === 'DELETE') {
        await service.deleteCategory(categoryId);
        writeAdminOk(response);
        return true;
      }

      writeAdminMethodNotAllowed(response);
      return true;
    }

    const sourcesMatch = url.pathname.match(
      /^\/api\/admin\/records\/categories\/([^/]+)\/sources$/
    );
    if (sourcesMatch) {
      if (request.method !== 'GET') {
        writeAdminMethodNotAllowed(response);
        return true;
      }

      const categoryId = decodeURIComponent(sourcesMatch[1]);
      writeAdminOk(response, { sources: await service.listSources(categoryId) });
      return true;
    }

    const uploadMatch = url.pathname.match(
      /^\/api\/admin\/records\/categories\/([^/]+)\/uploads$/
    );
    if (uploadMatch) {
      if (request.method !== 'POST') {
        writeAdminMethodNotAllowed(response);
        return true;
      }

      const categoryId = decodeURIComponent(uploadMatch[1]);
      const input = uploadSchema.parse(await readAdminJsonBody(request));
      writeAdminOk(response, { source: await service.uploadCbf(categoryId, input) });
      return true;
    }

    const sourceMatch = url.pathname.match(
      /^\/api\/admin\/records\/categories\/([^/]+)\/sources\/([^/]+)$/
    );
    if (sourceMatch) {
      const categoryId = decodeURIComponent(sourceMatch[1]);
      const fileName = decodeURIComponent(sourceMatch[2]);

      if (request.method === 'PATCH') {
        const input = updateSourceSchema.parse(await readAdminJsonBody(request));
        writeAdminOk(response, { source: await service.updateSource(categoryId, fileName, input) });
        return true;
      }

      if (request.method === 'DELETE') {
        await service.deleteSource(categoryId, fileName);
        writeAdminOk(response);
        return true;
      }

      writeAdminMethodNotAllowed(response);
      return true;
    }

    if (request.method === 'POST' && url.pathname === '/api/admin/records/publish') {
      writeAdminOk(response, { result: await service.publish() });
      return true;
    }

    return false;
  };
}

function writeAdminMethodNotAllowed(response: ServerResponse): void {
  response.writeHead(405, { 'content-type': 'application/json; charset=utf-8' });
  response.end(
    JSON.stringify({
      ok: false,
      code: 'ADMIN_METHOD_NOT_ALLOWED',
      message: '请求方法不支持'
    })
  );
}
