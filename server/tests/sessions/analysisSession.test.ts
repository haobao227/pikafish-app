import { describe, expect, test, vi } from 'vitest';

import type { EngineLease } from '../../src/engine/engineLease.js';
import type { EnginePoolLike, LeaseRequest } from '../../src/engine/enginePool.js';
import type { ServerMessage } from '../../src/protocol/messages.js';
import { AnalysisSession } from '../../src/sessions/analysisSession.js';

describe('AnalysisSession', () => {
  test('starts analysis and emits periodic aggregator snapshots', async () => {
    vi.useFakeTimers();

    try {
      const messages: ServerMessage[] = [];
      const pool = new FakeEnginePool();
      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send: (message) => messages.push(message)
      });

      await session.start('fen-a', 2);
      pool.emit('info depth 8 multipv 1 score cp 20 nodes 100 nps 200 pv h2e2 h9g7');

      await vi.advanceTimersByTimeAsync(100);

      expect(pool.requests).toMatchObject([{ multipv: 2, explainMode: false }]);
      expect(pool.leases[0]?.positions).toEqual(['fen-a']);
      expect(messages[0]).toEqual({
        type: 'analysis_state',
        active: true,
        fen: 'fen-a',
        multipv: 2
      });
      expect(messages[1]).toMatchObject({
        type: 'analysis_update',
        fen: 'fen-a',
        lines: [
          {
            multipv: 1,
            depth: 8,
            scoreCp: 20,
            pv: ['h2e2', 'h9g7']
          }
        ]
      });

      await session.dispose();
    } finally {
      vi.useRealTimers();
    }
  });

  test('updates an active position by replacing the lease and preserving explain mode', async () => {
    const pool = new FakeEnginePool();
    const messages: ServerMessage[] = [];
    const session = new AnalysisSession({
      enginePool: pool,
      updateMs: 100,
      send: (message) => messages.push(message)
    });

    await session.start('fen-a', 3, true);
    await session.updatePosition('fen-b');

    expect(pool.requests).toMatchObject([
      { multipv: 3, explainMode: true },
      { multipv: 3, explainMode: true }
    ]);
    expect(pool.leases[0]).toMatchObject({ stopCount: 1, disposeCount: 1 });
    expect(pool.leases[1]?.positions).toEqual(['fen-b']);
    expect(messages.at(-1)).toEqual({
      type: 'analysis_state',
      active: true,
      fen: 'fen-b',
      multipv: 3
    });

    await session.dispose();
  });

  test('accepts info emitted while setPositionAndGo is starting search', async () => {
    vi.useFakeTimers();

    try {
      const messages: ServerMessage[] = [];
      const pool = new FakeEnginePool();
      pool.emitDuringSetPosition =
        'info depth 6 multipv 1 score cp 12 nodes 50 nps 100 pv b0c2 h9g7';

      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send: (message) => messages.push(message)
      });

      await session.start('fen-a', 1);
      await vi.advanceTimersByTimeAsync(100);

      expect(messages[1]).toMatchObject({
        type: 'analysis_update',
        fen: 'fen-a',
        lines: [
          {
            multipv: 1,
            depth: 6,
            scoreCp: 12,
            pv: ['b0c2', 'h9g7']
          }
        ]
      });

      await session.dispose();
    } finally {
      vi.useRealTimers();
    }
  });

  test('records an inactive position and reports it when stopped', async () => {
    const messages: ServerMessage[] = [];
    const session = new AnalysisSession({
      enginePool: new FakeEnginePool(),
      updateMs: 100,
      send: (message) => messages.push(message)
    });

    await session.updatePosition('fen-only');
    await session.stop();

    expect(messages).toEqual([
      {
        type: 'analysis_state',
        active: false,
        fen: 'fen-only'
      }
    ]);
  });

  test('does not leave active state or timers when leasing fails', async () => {
    vi.useFakeTimers();

    try {
      const messages: ServerMessage[] = [];
      const pool = new FakeEnginePool();
      pool.failNextLease = new Error('engine unavailable');

      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send: (message) => messages.push(message)
      });

      await expect(session.start('fen-a', 1)).rejects.toThrow('engine unavailable');
      await vi.advanceTimersByTimeAsync(300);

      expect(messages).toEqual([]);
      await session.stop();
      expect(messages).toEqual([
        {
          type: 'analysis_state',
          active: false,
          fen: 'fen-a'
        }
      ]);
    } finally {
      vi.useRealTimers();
    }
  });
});

class FakeEnginePool implements EnginePoolLike {
  readonly requests: LeaseRequest[] = [];
  readonly leases: FakeEngineLease[] = [];
  failNextLease: Error | undefined;
  emitDuringSetPosition: string | undefined;

  async lease(request: LeaseRequest): Promise<EngineLease> {
    this.requests.push(request);

    if (this.failNextLease !== undefined) {
      throw this.failNextLease;
    }

    const lease = new FakeEngineLease(() => {
      if (this.emitDuringSetPosition !== undefined) {
        request.onLine(this.emitDuringSetPosition);
      }
    });
    this.leases.push(lease);
    return lease;
  }

  emit(line: string): void {
    this.requests.at(-1)?.onLine(line);
  }
}

class FakeEngineLease implements EngineLease {
  readonly positions: string[] = [];
  stopCount = 0;
  disposeCount = 0;

  constructor(private readonly onSetPosition: () => void = () => {}) {}

  async setPositionAndGo(fen: string): Promise<void> {
    this.positions.push(fen);
    this.onSetPosition();
  }

  async stop(): Promise<void> {
    this.stopCount += 1;
  }

  async dispose(): Promise<void> {
    this.disposeCount += 1;
  }
}
