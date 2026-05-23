import type { EnginePoolLike } from '../engine/enginePool.js';
import type { ServerMessage } from '../protocol/messages.js';
import { AnalysisSession } from './analysisSession.js';

export class SessionManager {
  constructor(
    private readonly enginePool: EnginePoolLike,
    private readonly updateMs: number
  ) {}

  create(send: (message: ServerMessage) => void): AnalysisSession {
    return new AnalysisSession({
      enginePool: this.enginePool,
      updateMs: this.updateMs,
      send
    });
  }
}
