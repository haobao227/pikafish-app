import type { IncomingMessage, ServerResponse } from 'node:http';

import {
  AppReleaseManifestError,
  type AppReleasePlatform,
  loadAppReleaseManifest
} from '../appRelease/appReleaseManifest.js';
import { writeJson } from './httpResponse.js';

export interface AppReleaseRouteOptions {
  root: string;
}

export function createAppReleaseRequestHandler(options: AppReleaseRouteOptions) {
  return async (request: IncomingMessage, response: ServerResponse): Promise<boolean> => {
    const url = new URL(request.url ?? '/', 'http://localhost');
    if (!url.pathname.startsWith('/api/app-release/')) {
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

    if (url.pathname !== '/api/app-release/latest') {
      writeJson(response, 404, {
        ok: false,
        code: 'not_found',
        message: 'Not found'
      });
      return true;
    }

    const platform = url.searchParams.get('platform') ?? 'android';
    if (platform !== 'android') {
      writeJson(response, 400, {
        ok: false,
        code: 'unsupported_platform',
        message: 'Unsupported app release platform'
      });
      return true;
    }

    try {
      const release = await loadAppReleaseManifest(options.root, platform as AppReleasePlatform);
      writeJson(response, 200, { ok: true, release });
      return true;
    } catch (error) {
      if (error instanceof AppReleaseManifestError) {
        const statusCode = error.code === 'release_not_configured' ? 404 : 500;
        writeJson(response, statusCode, {
          ok: false,
          code: error.code,
          message: error.message
        });
        return true;
      }

      writeJson(response, 500, {
        ok: false,
        code: 'app_release_error',
        message: 'App release error'
      });
      return true;
    }
  };
}
