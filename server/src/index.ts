import 'dotenv/config';

import { createServer } from 'node:http';

import { loadEnv } from './config/env.js';
import { EnginePool } from './engine/enginePool.js';
import { WebSocketGateway } from './gateway/websocketServer.js';
import { SessionManager } from './sessions/sessionManager.js';
import { logger } from './utils/logger.js';

const env = loadEnv();
const httpServer = createServer();
const enginePool = new EnginePool(env);
const sessionManager = new SessionManager(enginePool, env.ANALYSIS_UPDATE_MS);
const gateway = new WebSocketGateway({
  accessKey: env.ACCESS_KEY,
  sessionManager
});

gateway.attach(httpServer);

httpServer.listen(env.PORT, () => {
  logger.info('Pikafish analysis server listening', { port: env.PORT });
});
