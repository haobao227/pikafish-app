import type { AppEnv as EnvConfig } from '../config/env.js';
import type { MultiPv } from '../protocol/messages.js';
import { UciAdapter } from '../uci/uciAdapter.js';
import type { EngineLease } from './engineLease.js';

export interface LeaseRequest {
  multipv: MultiPv;
  explainMode?: boolean;
  signal?: AbortSignal;
  onQueued?(position: number, maxQueue: number): void;
  onLine(line: string): void;
}

export interface EnginePoolLike {
  lease(request: LeaseRequest): Promise<EngineLease>;
  snapshot?(): EnginePoolSnapshot;
}

export interface EnginePoolSnapshot {
  active: number;
  max: number;
  queued: number;
  rejected: number;
}

export class EnginePool implements EnginePoolLike {
  private active = 0;
  private rejected = 0;
  private readonly queue: QueuedLeaseRequest[] = [];

  constructor(private readonly env: EnvConfig) {}

  async lease(request: LeaseRequest): Promise<EngineLease> {
    if (request.signal?.aborted) {
      throw new Error('Analysis request cancelled');
    }

    if (this.active < this.env.MAX_ENGINE_PROCESSES) {
      return await this.startLease(request);
    }

    if (this.queue.length >= this.env.MAX_ENGINE_QUEUE) {
      this.rejected += 1;
      throw new Error('Server is busy; please retry later');
    }

    return await this.enqueue(request);
  }

  snapshot(): EnginePoolSnapshot {
    return {
      active: this.active,
      max: this.env.MAX_ENGINE_PROCESSES,
      queued: this.queue.length,
      rejected: this.rejected
    };
  }

  private async startLease(request: LeaseRequest): Promise<EngineLease> {
    if (request.signal?.aborted) {
      throw new Error('Analysis request cancelled');
    }

    this.active += 1;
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
      return new PooledEngineLease(adapter, () => this.releaseLease());
    } catch (error) {
      try {
        await adapter.dispose();
      } finally {
        this.releaseLease();
      }
      throw error;
    }
  }

  private enqueue(request: LeaseRequest): Promise<EngineLease> {
    return new Promise((resolve, reject) => {
      const queued: QueuedLeaseRequest = {
        request,
        resolve,
        reject,
        timeout: setTimeout(() => {
          if (this.removeQueued(queued)) {
            this.rejected += 1;
            reject(new Error('Engine queue timed out; please retry later'));
          }
        }, this.env.ENGINE_QUEUE_TIMEOUT_MS)
      };

      queued.abortHandler = () => {
        if (this.removeQueued(queued)) {
          reject(new Error('Analysis request cancelled'));
        }
      };
      request.signal?.addEventListener('abort', queued.abortHandler, { once: true });

      this.queue.push(queued);
      request.onQueued?.(this.queue.length, this.env.MAX_ENGINE_QUEUE);
    });
  }

  private removeQueued(queued: QueuedLeaseRequest): boolean {
    const index = this.queue.indexOf(queued);

    if (index === -1) {
      return false;
    }

    this.queue.splice(index, 1);
    this.clearQueuedTimers(queued);
    return true;
  }

  private clearQueuedTimers(queued: QueuedLeaseRequest): void {
    clearTimeout(queued.timeout);

    if (queued.abortHandler !== undefined) {
      queued.request.signal?.removeEventListener('abort', queued.abortHandler);
    }
  }

  private releaseLease(): void {
    this.active = Math.max(0, this.active - 1);
    this.startNextQueuedLease();
  }

  private startNextQueuedLease(): void {
    if (this.active >= this.env.MAX_ENGINE_PROCESSES) {
      return;
    }

    const queued = this.queue.shift();

    if (queued === undefined) {
      return;
    }

    this.clearQueuedTimers(queued);
    void this.startLease(queued.request).then(queued.resolve, queued.reject);
  }
}

class PooledEngineLease implements EngineLease {
  private released = false;

  constructor(
    private readonly inner: EngineLease,
    private readonly release: () => void
  ) {}

  async setPositionAndGo(fen: string): Promise<void> {
    await this.inner.setPositionAndGo(fen);
  }

  async startPonder(fen: string): Promise<void> {
    await this.inner.startPonder(fen);
  }

  async ponderHit(fen: string): Promise<void> {
    await this.inner.ponderHit(fen);
  }

  async stop(): Promise<void> {
    await this.inner.stop();
  }

  async dispose(): Promise<void> {
    if (this.released) {
      return;
    }

    this.released = true;

    try {
      await this.inner.dispose();
    } finally {
      this.release();
    }
  }
}

interface QueuedLeaseRequest {
  request: LeaseRequest;
  resolve(lease: EngineLease): void;
  reject(error: Error): void;
  timeout: NodeJS.Timeout;
  abortHandler?: () => void;
}
