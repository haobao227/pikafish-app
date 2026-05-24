import { describe, expect, test, vi } from 'vitest';

const mockState = vi.hoisted(() => {
  class FakeUciAdapter {
    static failStart: Error | undefined;
    disposeCount = 0;

    constructor() {
      mockState.adapters.push(this);
    }

    async start(): Promise<void> {
      if (FakeUciAdapter.failStart !== undefined) {
        throw FakeUciAdapter.failStart;
      }
    }

    async dispose(): Promise<void> {
      this.disposeCount += 1;
    }
  }

  return {
    adapters: [] as FakeUciAdapter[],
    FakeUciAdapter
  };
});

vi.mock('../../src/uci/uciAdapter.js', () => ({
  UciAdapter: mockState.FakeUciAdapter
}));

import { EnginePool } from '../../src/engine/enginePool.js';
import type { AppEnv } from '../../src/config/env.js';

describe('EnginePool', () => {
  test('disposes a partially started adapter when startup fails', async () => {
    mockState.adapters.length = 0;
    mockState.FakeUciAdapter.failStart = new Error('ready timeout');

    const pool = new EnginePool(createEnv());

    await expect(pool.lease({ multipv: 1, onLine: () => {} })).rejects.toThrow('ready timeout');
    expect(mockState.adapters).toHaveLength(1);
    expect(mockState.adapters[0]?.disposeCount).toBe(1);

    mockState.FakeUciAdapter.failStart = undefined;
  });
});

function createEnv(): AppEnv {
  return {
    NODE_ENV: 'test',
    PORT: 8787,
    ACCESS_KEY: 'test-key',
    PIKAFISH_BIN: 'fake-bin',
    PIKAFISH_WORKDIR: 'fake-workdir',
    PIKAFISH_EVALFILE: 'fake.nnue',
    ENGINE_THREADS: 1,
    ENGINE_HASH_MB: 16,
    ANALYSIS_UPDATE_MS: 100,
    ANALYSIS_MAX_MS: 60000,
    ANALYSIS_IDLE_MS: 120000,
    MAX_WS_CONNECTIONS: 32,
    WS_RATE_LIMIT_MAX_MESSAGES: 120,
    WS_RATE_LIMIT_WINDOW_MS: 10000
  };
}
