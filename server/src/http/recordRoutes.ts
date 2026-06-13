import type { IncomingMessage, ServerResponse } from 'node:http';

import {
  OnlineRecordCatalog,
  OnlineRecordCatalogError
} from '../records/onlineRecordCatalog.js';
import { writeJson } from './httpResponse.js';

export interface RecordRequestHandlerOptions {
  accessKey: string;
  catalog: OnlineRecordCatalog;
}

export function createRecordRequestHandler(options: RecordRequestHandlerOptions) {
  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (!url.pathname.startsWith('/api/records/')) {
      return false;
    }

    if (request.method !== 'GET') {
      writeJson(response, 405, {
        ok: false,
        code: 'method_not_allowed',
        message: 'Method not allowed'
      });
      return true;
    }

    if (request.headers['x-access-key'] !== options.accessKey) {
      writeJson(response, 401, {
        ok: false,
        code: 'unauthorized',
        message: 'Unauthorized'
      });
      return true;
    }

    try {
      if (url.pathname === '/api/records/categories') {
        writeJson(response, 200, {
          ok: true,
          categories: await options.catalog.listCategories()
        });
        return true;
      }

      const categoryMatch = url.pathname.match(
        /^\/api\/records\/categories\/([^/]+)\/records$/
      );
      if (categoryMatch) {
        const categoryId = decodeURIComponent(categoryMatch[1]);
        writeJson(response, 200, {
          ok: true,
          categoryId,
          records: await options.catalog.listRecords(categoryId)
        });
        return true;
      }

      const downloadMatch = url.pathname.match(
        /^\/api\/records\/records\/([^/]+)\/download$/
      );
      if (downloadMatch) {
        const body = await options.catalog.readPfc(decodeURIComponent(downloadMatch[1]));
        response.writeHead(200, { 'content-type': 'application/json; charset=utf-8' });
        response.end(body);
        return true;
      }

      writeJson(response, 404, { ok: false, code: 'not_found', message: 'Not found' });
      return true;
    } catch (error) {
      if (error instanceof OnlineRecordCatalogError) {
        const statusCode = error.code === 'record_locked' ? 403 : 404;
        writeJson(response, statusCode, {
          ok: false,
          code: error.code,
          message: error.message
        });
        return true;
      }

      writeJson(response, 500, {
        ok: false,
        code: 'catalog_invalid',
        message: 'Online record catalog error'
      });
      return true;
    }
  };
}
