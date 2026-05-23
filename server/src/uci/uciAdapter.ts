import { spawn, type ChildProcessWithoutNullStreams } from 'node:child_process';
import readline from 'node:readline';

import type { EngineLease } from '../engine/engineLease.js';

export interface UciAdapterOptions {
  bin: string;
  args?: string[];
  workdir: string;
  evalFile: string;
  threads: number;
  hashMb: number;
  multipv: 1 | 2 | 3;
  explainMode?: boolean;
  onLine: (line: string) => void;
}

export class UciAdapter implements EngineLease {
  private child: ChildProcessWithoutNullStreams | undefined;
  private stdoutReader: readline.Interface | undefined;
  private stderrReader: readline.Interface | undefined;
  private startPromise: Promise<void> | undefined;
  private exited = false;

  constructor(private readonly options: UciAdapterOptions) {}

  async start(): Promise<void> {
    if (this.child && !this.exited) {
      return this.startPromise ?? Promise.resolve();
    }

    this.startPromise = this.spawnAndInitialize();
    return this.startPromise;
  }

  async setPositionAndGo(fen: string): Promise<void> {
    await this.start();
    this.write(`position fen ${fen}`);
    this.write('go infinite');
  }

  async stop(): Promise<void> {
    if (!this.child || this.exited) {
      return;
    }

    this.write('stop');
  }

  async dispose(): Promise<void> {
    const child = this.child;

    this.startPromise = undefined;
    this.closeReaders();
    this.child = undefined;
    this.exited = true;

    if (!child || child.exitCode !== null || child.signalCode !== null) {
      return;
    }

    await new Promise<void>((resolve) => {
      const timer = setTimeout(() => {
        if (child.exitCode === null && child.signalCode === null) {
          child.kill();
        }
        resolve();
      }, 250);

      child.once('exit', () => {
        clearTimeout(timer);
        resolve();
      });

      try {
        child.stdin.write('quit\n');
        child.stdin.end();
      } catch {
        clearTimeout(timer);
        resolve();
      }
    });
  }

  private async spawnAndInitialize(): Promise<void> {
    this.exited = false;
    const child = spawn(this.options.bin, this.options.args ?? [], {
      cwd: this.options.workdir,
      windowsHide: true
    });

    this.child = child;

    child.on('error', () => {
      this.exited = true;
    });
    child.stdin.on('error', () => {
      this.exited = true;
    });

    const readyPromise = this.waitForReady(child);
    this.hookStderr(child);
    this.hookExit(child);

    this.write('uci');
    this.write(`setoption name Threads value ${this.options.threads}`);
    this.write(`setoption name Hash value ${this.options.hashMb}`);
    this.write(`setoption name EvalFile value ${this.options.evalFile}`);
    this.write(`setoption name MultiPV value ${this.options.multipv}`);

    if (this.options.explainMode !== undefined) {
      this.write(`setoption name ExplainMode value ${this.options.explainMode ? 'true' : 'false'}`);
    }

    this.write('isready');
    await readyPromise;
  }

  private waitForReady(child: ChildProcessWithoutNullStreams): Promise<void> {
    return new Promise((resolve, reject) => {
      let settled = false;
      const reader = readline.createInterface({ input: child.stdout, crlfDelay: Infinity });
      this.stdoutReader = reader;

      const cleanup = () => {
        child.off('error', onError);
        child.off('exit', onExit);
      };

      const settleResolve = () => {
        if (settled) {
          return;
        }
        settled = true;
        cleanup();
        resolve();
      };

      const settleReject = (error: Error) => {
        if (settled) {
          return;
        }
        settled = true;
        cleanup();
        reject(error);
      };

      const onError = (error: Error) => {
        this.exited = true;
        settleReject(error);
      };

      const onExit = (code: number | null, signal: NodeJS.Signals | null) => {
        this.exited = true;
        settleReject(new Error(`UCI engine exited before readyok: code ${code}, signal ${signal}`));
      };

      reader.on('line', (line) => {
        this.options.onLine(line);

        if (line === 'readyok') {
          settleResolve();
        }
      });

      child.once('error', onError);
      child.once('exit', onExit);
    });
  }

  private hookStderr(child: ChildProcessWithoutNullStreams): void {
    const reader = readline.createInterface({ input: child.stderr, crlfDelay: Infinity });
    this.stderrReader = reader;
    reader.on('line', () => {
      // Keep stderr drained so noisy engines cannot block the process.
    });
  }

  private hookExit(child: ChildProcessWithoutNullStreams): void {
    child.once('exit', () => {
      if (this.child === child) {
        this.exited = true;
        this.child = undefined;
        this.startPromise = undefined;
        this.closeReaders();
      }
    });
  }

  private write(command: string): void {
    if (!this.child || this.exited || !this.child.stdin.writable) {
      return;
    }

    this.child.stdin.write(`${command}\n`);
  }

  private closeReaders(): void {
    this.stdoutReader?.close();
    this.stderrReader?.close();
    this.stdoutReader = undefined;
    this.stderrReader = undefined;
  }
}
