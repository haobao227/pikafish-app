import type { IncomingHttpHeaders, IncomingMessage, ServerResponse } from 'node:http';

import { z } from 'zod';

import { AccessKeyRepository } from '../auth/accessKeyRepository.js';
import { AccessKeyAdminService } from './accessKeys/accessKeyAdminService.js';
import { createAccessKeyAdminRequestHandler } from './accessKeys/accessKeyAdminRoutes.js';
import { AdminBodyError } from './adminBody.js';
import { authenticateAdminRequest, type AdminHeaderReader } from './adminAuth.js';
import { writeAdminError, writeAdminOk } from './adminResponse.js';
import { AdminOverviewService } from './overview/adminOverviewService.js';
import { createRecordAdminRequestHandler } from './records/recordAdminRoutes.js';
import { RecordAdminService } from './records/recordAdminService.js';

export interface AdminRequestHandlerOptions {
  adminToken: string;
  importRoot: string;
  outputRoot: string;
  adminDataRoot: string;
}

export function createAdminRequestHandler(options: AdminRequestHandlerOptions) {
  const overviewService = new AdminOverviewService(options.outputRoot, options.adminDataRoot);
  const accessKeyHandler = createAccessKeyAdminRequestHandler(
    new AccessKeyAdminService({
      repository: new AccessKeyRepository(options.adminDataRoot)
    })
  );
  const recordHandler = createRecordAdminRequestHandler(
    new RecordAdminService({
      importRoot: options.importRoot,
      outputRoot: options.outputRoot,
      adminDataRoot: options.adminDataRoot
    })
  );

  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (!url.pathname.startsWith('/api/admin/')) {
      return false;
    }

    const auth = authenticateAdminRequest(headerReader(request.headers), options.adminToken);
    if (!auth.ok) {
      writeAdminError(response, 401, auth.code, auth.message);
      return true;
    }

    try {
      if (request.method === 'GET' && url.pathname === '/api/admin/me') {
        writeAdminOk(response, { admin: auth.admin });
        return true;
      }

      if (request.method === 'GET' && url.pathname === '/api/admin/overview') {
        writeAdminOk(response, { overview: await overviewService.getOverview() });
        return true;
      }

      if (await accessKeyHandler(request, response)) {
        return true;
      }

      if (await recordHandler(request, response)) {
        return true;
      }

      writeAdminError(response, 404, 'ADMIN_NOT_FOUND', '后台接口不存在');
      return true;
    } catch (error) {
      if (error instanceof AdminBodyError) {
        writeAdminError(response, error.statusCode, error.code, error.message);
        return true;
      }

      if (error instanceof z.ZodError) {
        writeAdminError(response, 400, 'ADMIN_BAD_REQUEST', '请求参数不正确', error.issues);
        return true;
      }

      writeAdminError(
        response,
        400,
        'ADMIN_BAD_REQUEST',
        error instanceof Error ? error.message : String(error)
      );
      return true;
    }
  };
}

function headerReader(headers: IncomingHttpHeaders): AdminHeaderReader {
  return {
    get(name: string): string | null {
      const value = headers[name.toLowerCase()];
      if (Array.isArray(value)) {
        return value[0] ?? null;
      }

      return value ?? null;
    }
  };
}
