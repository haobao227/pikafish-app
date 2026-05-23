import type { AppEnv as EnvConfig } from '../config/env.js';
import type { MultiPv } from '../protocol/messages.js';
import { UciAdapter } from '../uci/uciAdapter.js';
import type { EngineLease } from './engineLease.js';

export interface LeaseRequest {
  multipv: MultiPv;
  explainMode?: boolean;
  onLine(line: string): void;
}

export interface EnginePoolLike {
  lease(request: LeaseRequest): Promise<EngineLease>;
}

export class EnginePool implements EnginePoolLike {
  constructor(private readonly env: EnvConfig) {}

  async lease(request: LeaseRequest): Promise<EngineLease> {
    const adapter = new UciAdapter({
      bin: this.env.PIKAFISH_BIN,
      workdir: this.env.PIKAFISH_WORKDIR,
      evalFile: this.env.PIKAFISH_EVALFILE,
      threads: this.env.ENGINE_THREADS,
      hashMb: this.env.ENGINE_HASH_MB,
      multipv: request.multipv,
      explainMode: request.explainMode,
      onLine: request.onLine
    });

    try {
      await adapter.start();
      return adapter;
    } catch (error) {
      await adapter.dispose();
      throw error;
    }
  }
}
