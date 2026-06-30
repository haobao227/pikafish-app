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

  test('does not emit restart snapshots before the new engine starts', async () => {
    vi.useFakeTimers();

    try {
      const pool = new FakeEnginePool();
      const messages: ServerMessage[] = [];
      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send: (message) => messages.push(message)
      });

      await session.start('fen-a', 1);
      pool.emit('info depth 4 multipv 1 score cp 7 pv h2e2');
      await vi.advanceTimersByTimeAsync(100);
      expect(messages).toHaveLength(2);

      const resumeLease = createDeferred<void>();
      pool.delayNextLease = resumeLease.promise;

      const restarting = session.updatePosition('fen-b');
      await Promise.resolve();
      await Promise.resolve();
      await vi.advanceTimersByTimeAsync(300);

      expect(messages).toHaveLength(2);

      resumeLease.resolve();
      await restarting;

      expect(messages[2]).toEqual({
        type: 'analysis_state',
        active: true,
        fen: 'fen-b',
        multipv: 1
      });

      await session.dispose();
    } finally {
      vi.useRealTimers();
    }
  });

  test('ignores lines emitted by a disposed old lease after restart', async () => {
    vi.useFakeTimers();

    try {
      const messages: ServerMessage[] = [];
      const pool = new FakeEnginePool();
      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send: (message) => messages.push(message)
      });

      await session.start('fen-a', 1);
      const oldLease = pool.leases[0];

      await session.updatePosition('fen-b');
      oldLease?.emit('info depth 20 multipv 1 score cp 99 pv h2e2');
      pool.leases[1]?.emit('info depth 5 multipv 1 score cp 10 pv b0c2');

      await vi.advanceTimersByTimeAsync(100);

      expect(messages.at(-1)).toMatchObject({
        type: 'analysis_update',
        fen: 'fen-b',
        lines: [
          {
            depth: 5,
            scoreCp: 10,
            pv: ['b0c2']
          }
        ]
      });

      await session.dispose();
    } finally {
      vi.useRealTimers();
    }
  });

  test('reports engine errors and inactive state when leasing fails', async () => {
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

      expect(messages).toEqual([
        {
          type: 'analysis_error',
          code: 'SESSION_FAILED',
          message: 'engine unavailable',
          retryable: true
        },
        {
          type: 'analysis_state',
          active: false,
          fen: 'fen-a',
          multipv: 1
        }
      ]);
    } finally {
      vi.useRealTimers();
    }
  });

  test('forwards engine queue position updates before analysis starts', async () => {
    const messages: ServerMessage[] = [];
    const pool = new FakeEnginePool();
    pool.queuePosition = { position: 2, maxQueue: 20 };
    const session = new AnalysisSession({
      enginePool: pool,
      updateMs: 100,
      send: (message) => messages.push(message)
    });

    await session.start('fen-a', 1);

    expect(messages[0]).toEqual({
      type: 'analysis_queued',
      position: 2,
      maxQueue: 20
    });
    expect(messages[1]).toEqual({
      type: 'analysis_state',
      active: true,
      fen: 'fen-a',
      multipv: 1
    });

    await session.dispose();
  });

  test('does not resurrect a pending start after stop', async () => {
    vi.useFakeTimers();

    try {
      const messages: ServerMessage[] = [];
      const pool = new FakeEnginePool();
      const resumeLease = createDeferred<void>();
      pool.delayNextLease = resumeLease.promise;

      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send: (message) => messages.push(message)
      });

      const starting = session.start('fen-a', 1);
      await Promise.resolve();
      await session.stop();

      resumeLease.resolve();
      await starting;
      pool.leases[0]?.emit('info depth 4 multipv 1 score cp 7 pv h2e2');
      await vi.advanceTimersByTimeAsync(100);

      expect(pool.leases[0]).toMatchObject({ stopCount: 0, disposeCount: 1, positions: [] });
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

  test('reports callback errors and stops analysis when snapshot send fails', async () => {
    vi.useFakeTimers();

    try {
      const messages: ServerMessage[] = [];
      const pool = new FakeEnginePool();
      const send = vi.fn((message: ServerMessage) => {
        if (message.type === 'analysis_update') {
          throw new Error('socket closed');
        }

        messages.push(message);
      });

      const session = new AnalysisSession({
        enginePool: pool,
        updateMs: 100,
        send
      });

      await session.start('fen-a', 1);
      pool.emit('info depth 8 multipv 1 score cp 20 pv h2e2');

      await vi.advanceTimersByTimeAsync(100);
      await vi.advanceTimersByTimeAsync(100);

      expect(messages).toEqual([
        {
          type: 'analysis_state',
          active: true,
          fen: 'fen-a',
          multipv: 1
        },
        {
          type: 'analysis_error',
          code: 'SESSION_FAILED',
          message: 'socket closed',
          retryable: true
        },
        {
          type: 'analysis_state',
          active: false,
          fen: 'fen-a',
          multipv: 1
        }
      ]);
      expect(pool.leases[0]).toMatchObject({ stopCount: 1, disposeCount: 1 });

      await session.dispose();
    } finally {
      vi.useRealTimers();
    }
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

  test('does not leave timers running after leasing fails', async () => {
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

      expect(messages).toHaveLength(2);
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
  delayNextLease: Promise<void> | undefined;
  queuePosition: { position: number; maxQueue: number } | undefined;

  async lease(request: LeaseRequest): Promise<EngineLease> {
    this.requests.push(request);
    if (this.queuePosition !== undefined) {
      request.onQueued?.(this.queuePosition.position, this.queuePosition.maxQueue);
      this.queuePosition = undefined;
    }

    if (this.failNextLease !== undefined) {
      throw this.failNextLease;
    }

    if (this.delayNextLease !== undefined) {
      await this.delayNextLease;
      this.delayNextLease = undefined;
    }

    const lease = new FakeEngineLease(() => {
      if (this.emitDuringSetPosition !== undefined) {
        request.onLine(this.emitDuringSetPosition);
      }
    }, request.onLine);
    this.leases.push(lease);
    return lease;
  }

  emit(line: string): void {
    this.requests.at(-1)?.onLine(line);
  }
}

function createDeferred<T>() {
  let resolve: (value: T | PromiseLike<T>) => void = () => {};
  let reject: (reason?: unknown) => void = () => {};
  const promise = new Promise<T>((innerResolve, innerReject) => {
    resolve = innerResolve;
    reject = innerReject;
  });

  return { promise, resolve, reject };
}

class FakeEngineLease implements EngineLease {
  readonly positions: string[] = [];
  stopCount = 0;
  disposeCount = 0;

  constructor(
    private readonly onSetPosition: () => void = () => {},
    private readonly onLine: (line: string) => void = () => {}
  ) {}

  async setPositionAndGo(fen: string): Promise<void> {
    this.positions.push(fen);
    this.onSetPosition();
  }

  async startPonder(fen: string): Promise<void> {
    this.positions.push(fen);
    this.onSetPosition();
  }

  async ponderHit(fen: string): Promise<void> {
    void fen;
  }

  emit(line: string): void {
    this.onLine(line);
  }

  async stop(): Promise<void> {
    this.stopCount += 1;
  }

  async dispose(): Promise<void> {
    this.disposeCount += 1;
  }
}
