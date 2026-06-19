import type { IncomingMessage, ServerResponse } from 'node:http';

import type { AccessKeyService } from '../auth/accessKeyService.js';
import { authenticateRequest } from '../auth/requestAuth.js';
import {
  OnlineRecordCatalog,
  OnlineRecordCatalogError
} from '../records/onlineRecordCatalog.js';
import { writeJson } from './httpResponse.js';

export interface RecordRequestHandlerOptions {
  legacyAccessKey: string;
  accessKeyService: Pick<AccessKeyService, 'legacyIdentity' | 'validateSecret' | 'hasEntitlement'>;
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

    try {
      if (url.pathname === '/api/records/categories') {
        const categories = await options.catalog.listCategories();
        writeJson(response, 200, {
          ok: true,
          categories: categories.map((category) => ({
            ...category,
            locked: !options.accessKeyService.hasEntitlement(
              auth.identity,
              category.entitlementKey ?? 'records_free'
            )
          }))
        });
        return true;
      }

      const categoryMatch = url.pathname.match(
        /^\/api\/records\/categories\/([^/]+)\/records$/
      );
      if (categoryMatch) {
        const categoryId = decodeURIComponent(categoryMatch[1]);
        const records = await options.catalog.listRecords(categoryId);
        writeJson(response, 200, {
          ok: true,
          categoryId,
          records: records.map((record) => ({
            ...record,
            locked: !options.accessKeyService.hasEntitlement(
              auth.identity,
              record.entitlementKey ?? 'records_free'
            )
          }))
        });
        return true;
      }

      const downloadMatch = url.pathname.match(
        /^\/api\/records\/records\/([^/]+)\/download$/
      );
      if (downloadMatch) {
        const recordId = decodeURIComponent(downloadMatch[1]);
        const record = await options.catalog.getRecord(recordId);
        if (
          !options.accessKeyService.hasEntitlement(
            auth.identity,
            record.entitlementKey ?? 'records_free'
          )
        ) {
          writeJson(response, 403, {
            ok: false,
            code: 'ENTITLEMENT_REQUIRED',
            message: '当前用户 Key 没有下载这份棋谱的权限'
          });
          return true;
        }

        const body = await options.catalog.readPfc(recordId);
        response.writeHead(200, { 'content-type': 'application/json; charset=utf-8' });
        response.end(body);
        return true;
      }

      writeJson(response, 404, { ok: false, code: 'not_found', message: 'Not found' });
      return true;
    } catch (error) {
      if (error instanceof OnlineRecordCatalogError) {
        writeJson(response, 404, {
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
