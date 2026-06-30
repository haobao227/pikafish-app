import { describe, expect, test, vi } from 'vitest';

const mockState = vi.hoisted(() => {
  class FakeUciAdapter {
    static failStart: Error | undefined;
    static startCalls = 0;
    disposeCount = 0;

    constructor() {
      mockState.adapters.push(this);
    }

    async start(): Promise<void> {
      FakeUciAdapter.startCalls += 1;
      if (FakeUciAdapter.failStart !== undefined) {
        throw FakeUciAdapter.failStart;
      }
    }

    async setPositionAndGo(): Promise<void> {}

    async startPonder(): Promise<void> {}

    async ponderHit(): Promise<void> {}

    async stop(): Promise<void> {}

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
  test('queues lease requests above the active engine limit and starts them after release', async () => {
    resetMockState();
    const pool = new EnginePool(
      createEnv({
        MAX_ENGINE_PROCESSES: 1,
        MAX_ENGINE_QUEUE: 2,
        ENGINE_QUEUE_TIMEOUT_MS: 1000
      })
    );

    const first = await pool.lease({ multipv: 1, onLine: () => {} });
    const secondPromise = pool.lease({ multipv: 1, onLine: () => {} });

    await Promise.resolve();
    expect(pool.snapshot()).toMatchObject({
      active: 1,
      max: 1,
      queued: 1,
      rejected: 0
    });
    expect(mockState.FakeUciAdapter.startCalls).toBe(1);

    await first.dispose();
    const second = await secondPromise;

    expect(pool.snapshot()).toMatchObject({
      active: 1,
      max: 1,
      queued: 0,
      rejected: 0
    });
    expect(mockState.FakeUciAdapter.startCalls).toBe(2);

    await second.dispose();
    expect(pool.snapshot()).toMatchObject({ active: 0, queued: 0 });
  });

  test('rejects new lease requests when the queue is full', async () => {
    resetMockState();
    const pool = new EnginePool(
      createEnv({
        MAX_ENGINE_PROCESSES: 1,
        MAX_ENGINE_QUEUE: 1,
        ENGINE_QUEUE_TIMEOUT_MS: 1000
      })
    );

    const first = await pool.lease({ multipv: 1, onLine: () => {} });
    const queued = pool.lease({ multipv: 1, onLine: () => {} });

    await expect(pool.lease({ multipv: 1, onLine: () => {} })).rejects.toThrow(
      'Server is busy; please retry later'
    );
    expect(pool.snapshot()).toMatchObject({ active: 1, queued: 1, rejected: 1 });

    await first.dispose();
    await (await queued).dispose();
  });

  test('removes a queued lease request when it is aborted', async () => {
    resetMockState();
    const pool = new EnginePool(
      createEnv({
        MAX_ENGINE_PROCESSES: 1,
        MAX_ENGINE_QUEUE: 2,
        ENGINE_QUEUE_TIMEOUT_MS: 1000
      })
    );
    const abortController = new AbortController();

    const first = await pool.lease({ multipv: 1, onLine: () => {} });
    const queued = pool.lease({
      multipv: 1,
      onLine: () => {},
      signal: abortController.signal
    });

    abortController.abort();

    await expect(queued).rejects.toThrow('Analysis request cancelled');
    expect(pool.snapshot()).toMatchObject({ active: 1, queued: 0, rejected: 0 });

    await first.dispose();
  });

  test('disposes a partially started adapter when startup fails', async () => {
    resetMockState();
    mockState.FakeUciAdapter.failStart = new Error('ready timeout');

    const pool = new EnginePool(createEnv());

    await expect(pool.lease({ multipv: 1, onLine: () => {} })).rejects.toThrow('ready timeout');
    expect(mockState.adapters).toHaveLength(1);
    expect(mockState.adapters[0]?.disposeCount).toBe(1);

    mockState.FakeUciAdapter.failStart = undefined;
  });
});

function resetMockState(): void {
  mockState.adapters.length = 0;
  mockState.FakeUciAdapter.failStart = undefined;
  mockState.FakeUciAdapter.startCalls = 0;
}

function createEnv(overrides: Partial<AppEnv> = {}): AppEnv {
  return {
    NODE_ENV: 'test',
    PORT: 8787,
    ACCESS_KEY: 'test-key',
    ADMIN_TOKEN: 'test-admin-token',
    ADMIN_DATA_ROOT: 'data/admin',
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
    WS_RATE_LIMIT_WINDOW_MS: 10000,
    MAX_ENGINE_PROCESSES: 3,
    MAX_ENGINE_QUEUE: 20,
    ENGINE_QUEUE_TIMEOUT_MS: 15000,
    ALERT_ACTIVE_CONNECTIONS_WARN: 30,
    ALERT_ENGINE_ACTIVE_WARN: 3,
    ALERT_ENGINE_QUEUE_WARN: 5,
    ALERT_ENGINE_REJECTED_WARN: 1,
    ALERT_STATE_FILE: 'logs/alert-state.json',
    ONLINE_RECORD_IMPORT_ROOT: 'data/online-record-import',
    ONLINE_RECORD_ROOT: 'data/online-records',
    PROBE_TIMEOUT_MS: 5000,
    ...overrides
  };
}
