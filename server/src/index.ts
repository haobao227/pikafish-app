import 'dotenv/config';

import { createServer } from 'node:http';

import { createAdminRequestHandler } from './admin/adminRoutes.js';
import { AccessKeyRepository } from './auth/accessKeyRepository.js';
import { AccessKeyService } from './auth/accessKeyService.js';
import { loadEnv } from './config/env.js';
import { EnginePool } from './engine/enginePool.js';
import { EngineAssetRepository } from './engineAssets/engineAssetRepository.js';
import { WebSocketGateway } from './gateway/websocketServer.js';
import { createEngineAssetRequestHandler } from './http/engineAssetRoutes.js';
import { createAppReleaseRequestHandler } from './http/appReleaseRoutes.js';
import { createMeRequestHandler } from './http/meRoutes.js';
import { createRecordRequestHandler } from './http/recordRoutes.js';
import { createStatusRequestHandler } from './http/statusRoutes.js';
import { OnlineRecordCatalog } from './records/onlineRecordCatalog.js';
import { ServerRuntimeState } from './runtime/serverRuntimeState.js';
import { SessionManager } from './sessions/sessionManager.js';
import { logger } from './utils/logger.js';

const env = loadEnv();
const runtimeState = new ServerRuntimeState();
const enginePool = new EnginePool(env);
const accessKeyRepository = new AccessKeyRepository(env.ADMIN_DATA_ROOT);
const accessKeyService = new AccessKeyService({ repository: accessKeyRepository });
const statusHandler = createStatusRequestHandler({
  accessKey: env.ACCESS_KEY,
  accessKeyService,
  runtimeState,
  enginePool
});
const recordHandler = createRecordRequestHandler({
  legacyAccessKey: env.ACCESS_KEY,
  accessKeyService,
  catalog: new OnlineRecordCatalog(env.ONLINE_RECORD_ROOT)
});
const engineAssetHandler = createEngineAssetRequestHandler({
  repository: new EngineAssetRepository(env.ENGINE_ASSET_ROOT)
});
const appReleaseHandler = createAppReleaseRequestHandler({
  root: env.APP_RELEASE_ROOT
});
const meHandler = createMeRequestHandler({
  legacyAccessKey: env.ACCESS_KEY,
  accessKeyService
});
const adminHandler = createAdminRequestHandler({
  adminToken: env.ADMIN_TOKEN,
  importRoot: env.ONLINE_RECORD_IMPORT_ROOT,
  outputRoot: env.ONLINE_RECORD_ROOT,
  adminDataRoot: env.ADMIN_DATA_ROOT
});
const httpServer = createServer(async (request, response) => {
  if (await meHandler(request, response)) {
    return;
  }

  if (await adminHandler(request, response)) {
    return;
  }

  if (await engineAssetHandler(request, response)) {
    return;
  }

  if (await appReleaseHandler(request, response)) {
    return;
  }

  if (await recordHandler(request, response)) {
    return;
  }

  statusHandler(request, response);
});
const sessionManager = new SessionManager(enginePool, env.ANALYSIS_UPDATE_MS);
const gateway = new WebSocketGateway({
  accessKey: env.ACCESS_KEY,
  accessKeyService,
  sessionManager,
  runtimeState,
  maxConnections: env.MAX_WS_CONNECTIONS,
  rateLimit: {
    maxMessages: env.WS_RATE_LIMIT_MAX_MESSAGES,
    windowMs: env.WS_RATE_LIMIT_WINDOW_MS
  }
});

gateway.attach(httpServer);

const onListening = () => {
  logger.info('Pikafish analysis server listening', {
    host: env.HOST ?? 'all interfaces',
    port: env.PORT
  });
};

if (env.HOST) {
  httpServer.listen(env.PORT, env.HOST, onListening);
} else {
  httpServer.listen(env.PORT, onListening);
}
