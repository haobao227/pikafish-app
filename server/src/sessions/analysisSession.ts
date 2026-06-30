import type { EngineLease } from '../engine/engineLease.js';
import type { EnginePoolLike } from '../engine/enginePool.js';
import { analysisErrorMessage, type MultiPv, type ServerMessage } from '../protocol/messages.js';
import { AnalysisAggregator } from '../uci/analysisAggregator.js';
import { parseUciInfoLine } from '../uci/uciParser.js';

export interface AnalysisSessionOptions {
  enginePool: EnginePoolLike;
  updateMs: number;
  send(message: ServerMessage): void;
}

export class AnalysisSession {
  private lease: EngineLease | undefined;
  private aggregator: AnalysisAggregator | undefined;
  private timer: NodeJS.Timeout | undefined;
  private currentFen: string | undefined;
  private multipv: MultiPv = 1;
  private explainMode = false;
  private pondering = false;
  private generation = 0;
  private disposed = false;
  private pendingLeaseAbort: AbortController | undefined;

  constructor(private readonly options: AnalysisSessionOptions) {}

  async start(fen: string, multipv: MultiPv, explainMode = false): Promise<void> {
    if (this.disposed) {
      throw new Error('Analysis session has been disposed');
    }

    const generation = this.nextGeneration();
    await this.clearActiveLease();

    this.currentFen = fen;
    this.multipv = multipv;
    this.explainMode = explainMode;
    this.pondering = false;

    const aggregator = new AnalysisAggregator(fen);
    this.aggregator = aggregator;
    const leaseAbort = new AbortController();
    this.pendingLeaseAbort = leaseAbort;
    let lease: EngineLease | undefined;
    let searchStarted = false;

    try {
      lease = await this.options.enginePool.lease({
        multipv,
        explainMode,
        signal: leaseAbort.signal,
        onQueued: (position, maxQueue) => {
          if (this.isCurrentGeneration(generation)) {
            this.safeSend({ type: 'analysis_queued', position, maxQueue });
          }
        },
        onLine: (line) => this.acceptEngineLine(line, generation, aggregator)
      });
      this.clearPendingLeaseAbort(leaseAbort);

      if (!this.isCurrentGeneration(generation)) {
        await this.disposeStaleLease(lease, searchStarted);
        return;
      }

      await lease.setPositionAndGo(fen);
      searchStarted = true;

      if (!this.isCurrentGeneration(generation)) {
        await this.disposeStaleLease(lease, searchStarted);
        return;
      }
    } catch (error) {
      this.clearPendingLeaseAbort(leaseAbort);
      await this.disposeLeaseQuietly(lease);
      if (this.isCurrentGeneration(generation)) {
        this.aggregator = undefined;
        this.lease = undefined;
        this.stopTimer();
        this.safeSendError(error);
        this.safeSend({ type: 'analysis_state', active: false, fen, multipv });
      }
      throw error;
    }

    this.lease = lease;
    this.startTimer(generation, aggregator);
    this.safeSend({ type: 'analysis_state', active: true, fen, multipv });
  }

  async startPonder(fen: string, multipv: MultiPv, explainMode = false): Promise<void> {
    if (this.disposed) {
      throw new Error('Analysis session has been disposed');
    }

    const generation = this.nextGeneration();
    await this.clearActiveLease();

    this.currentFen = fen;
    this.multipv = multipv;
    this.explainMode = explainMode;
    this.pondering = true;

    const aggregator = new AnalysisAggregator(fen);
    this.aggregator = aggregator;
    const leaseAbort = new AbortController();
    this.pendingLeaseAbort = leaseAbort;
    let lease: EngineLease | undefined;
    let searchStarted = false;

    try {
      lease = await this.options.enginePool.lease({
        multipv,
        explainMode,
        signal: leaseAbort.signal,
        onQueued: (position, maxQueue) => {
          if (this.isCurrentGeneration(generation)) {
            this.safeSend({ type: 'analysis_queued', position, maxQueue });
          }
        },
        onLine: (line) => this.acceptEngineLine(line, generation, aggregator)
      });
      this.clearPendingLeaseAbort(leaseAbort);

      if (!this.isCurrentGeneration(generation)) {
        await this.disposeStaleLease(lease, searchStarted);
        return;
      }

      await lease.startPonder(fen);
      searchStarted = true;

      if (!this.isCurrentGeneration(generation)) {
        await this.disposeStaleLease(lease, searchStarted);
        return;
      }
    } catch (error) {
      this.clearPendingLeaseAbort(leaseAbort);
      await this.disposeLeaseQuietly(lease);
      if (this.isCurrentGeneration(generation)) {
        this.aggregator = undefined;
        this.lease = undefined;
        this.pondering = false;
        this.stopTimer();
        this.safeSendError(error);
        this.safeSend({ type: 'analysis_state', active: false, fen, multipv });
      }
      throw error;
    }

    this.lease = lease;
  }

  async ponderHit(fen: string): Promise<void> {
    this.currentFen = fen;

    const lease = this.lease;
    const aggregator = this.aggregator;
    if (lease === undefined || aggregator === undefined || !this.pondering) {
      await this.start(fen, this.multipv, this.explainMode);
      return;
    }

    const generation = this.generation;
    this.pondering = false;
    try {
      await lease.ponderHit(fen);
      if (!this.isCurrentGeneration(generation)) {
        return;
      }
      this.startTimer(generation, aggregator);
      this.safeSend({ type: 'analysis_state', active: true, fen, multipv: this.multipv });
    } catch (error) {
      await this.failCurrentAnalysis(generation, error);
      throw error;
    }
  }

  async stopPonder(): Promise<void> {
    if (!this.pondering) {
      return;
    }
    await this.stop();
  }

  async updatePosition(fen: string): Promise<void> {
    this.currentFen = fen;

    if (this.lease === undefined) {
      return;
    }

    await this.start(fen, this.multipv, this.explainMode);
  }

  async stop(): Promise<void> {
    this.nextGeneration();
    this.stopTimer();
    this.pondering = false;
    await this.clearActiveLease();
    this.safeSend({ type: 'analysis_state', active: false, fen: this.currentFen });
  }

  async dispose(): Promise<void> {
    this.disposed = true;
    this.nextGeneration();
    this.stopTimer();
    this.pondering = false;
    await this.clearActiveLease();
  }

  private acceptEngineLine(
    line: string,
    generation: number,
    aggregator: AnalysisAggregator
  ): void {
    if (!this.isCurrentGeneration(generation) || this.aggregator !== aggregator) {
      return;
    }

    try {
      const parsed = parseUciInfoLine(line);

      if (parsed !== null) {
        aggregator.accept(parsed);
      }
    } catch (error) {
      void this.failCurrentAnalysis(generation, error);
    }
  }

  private startTimer(generation: number, aggregator: AnalysisAggregator): void {
    this.stopTimer();
    this.timer = setInterval(() => {
      if (!this.isCurrentGeneration(generation) || this.aggregator !== aggregator) {
        return;
      }

      try {
        this.options.send(aggregator.snapshot());
      } catch (error) {
        void this.failCurrentAnalysis(generation, error);
      }
    }, this.options.updateMs);
  }

  private stopTimer(): void {
    if (this.timer !== undefined) {
      clearInterval(this.timer);
      this.timer = undefined;
    }
  }

  private async clearActiveLease(): Promise<void> {
    this.stopTimer();
    this.pendingLeaseAbort?.abort();
    this.pendingLeaseAbort = undefined;

    const lease = this.lease;
    this.lease = undefined;
    this.aggregator = undefined;
    this.pondering = false;

    if (lease === undefined) {
      return;
    }

    await this.stopLeaseQuietly(lease);
    await this.disposeLeaseQuietly(lease);
  }

  private async stopLeaseQuietly(lease: EngineLease): Promise<void> {
    try {
      await lease.stop();
    } catch {
      // Stop is best-effort during teardown; dispose below owns process cleanup.
    }
  }

  private async disposeLeaseQuietly(lease: EngineLease | undefined): Promise<void> {
    if (lease === undefined) {
      return;
    }

    try {
      await lease.dispose();
    } catch {
      // Nothing else can safely recover a lease that failed disposal.
    }
  }

  private async disposeStaleLease(lease: EngineLease, searchStarted: boolean): Promise<void> {
    if (searchStarted) {
      await this.stopLeaseQuietly(lease);
    }

    await this.disposeLeaseQuietly(lease);
  }

  private async failCurrentAnalysis(generation: number, error: unknown): Promise<void> {
    if (!this.isCurrentGeneration(generation)) {
      return;
    }

    this.nextGeneration();
    const fen = this.currentFen;
    const multipv = this.multipv;

    this.safeSendError(error);
    await this.clearActiveLease();
    this.safeSend({ type: 'analysis_state', active: false, fen, multipv });
  }

  private nextGeneration(): number {
    this.generation += 1;
    return this.generation;
  }

  private clearPendingLeaseAbort(leaseAbort: AbortController): void {
    if (this.pendingLeaseAbort === leaseAbort) {
      this.pendingLeaseAbort = undefined;
    }
  }

  private isCurrentGeneration(generation: number): boolean {
    return !this.disposed && this.generation === generation;
  }

  private safeSendError(error: unknown): void {
    this.safeSend(
      analysisErrorMessage(
        'SESSION_FAILED',
        error instanceof Error ? error.message : 'Analysis session failed',
        true
      )
    );
  }

  private safeSend(message: ServerMessage): void {
    try {
      this.options.send(message);
    } catch {
      // The connection may already be gone; lifecycle cleanup must still continue.
    }
  }
}
