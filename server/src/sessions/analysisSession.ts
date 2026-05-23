import type { EngineLease } from '../engine/engineLease.js';
import type { EnginePoolLike } from '../engine/enginePool.js';
import type { MultiPv, ServerMessage } from '../protocol/messages.js';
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

  constructor(private readonly options: AnalysisSessionOptions) {}

  async start(fen: string, multipv: MultiPv, explainMode = false): Promise<void> {
    await this.clearActiveLease();

    this.currentFen = fen;
    this.multipv = multipv;
    this.explainMode = explainMode;

    const aggregator = new AnalysisAggregator(fen);
    this.aggregator = aggregator;
    let lease: EngineLease | undefined;

    try {
      lease = await this.options.enginePool.lease({
        multipv,
        explainMode,
        onLine: (line) => this.acceptEngineLine(line)
      });
      await lease.setPositionAndGo(fen);
    } catch (error) {
      await this.disposeLeaseQuietly(lease);
      this.aggregator = undefined;
      this.lease = undefined;
      this.stopTimer();
      throw error;
    }

    this.lease = lease;
    this.startTimer();
    this.options.send({ type: 'analysis_state', active: true, fen, multipv });
  }

  async updatePosition(fen: string): Promise<void> {
    this.currentFen = fen;

    if (this.lease === undefined) {
      return;
    }

    await this.start(fen, this.multipv, this.explainMode);
  }

  async stop(): Promise<void> {
    this.stopTimer();
    await this.clearActiveLease();
    this.options.send({ type: 'analysis_state', active: false, fen: this.currentFen });
  }

  async dispose(): Promise<void> {
    this.stopTimer();
    await this.clearActiveLease();
  }

  private acceptEngineLine(line: string): void {
    const parsed = parseUciInfoLine(line);

    if (parsed !== null) {
      this.aggregator?.accept(parsed);
    }
  }

  private startTimer(): void {
    this.stopTimer();
    this.timer = setInterval(() => {
      const update = this.aggregator?.snapshot();

      if (update !== undefined) {
        this.options.send(update);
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

    const lease = this.lease;
    this.lease = undefined;
    this.aggregator = undefined;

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
}
