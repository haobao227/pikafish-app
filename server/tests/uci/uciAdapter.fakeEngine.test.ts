import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { afterEach, describe, expect, test } from 'vitest';

import { UciAdapter } from '../../src/uci/uciAdapter.js';

const dirname = path.dirname(fileURLToPath(import.meta.url));
const fakeEnginePath = path.resolve(dirname, '../fixtures/fake-pikafish.cjs');

describe('UciAdapter with fake Pikafish engine', () => {
  let adapter: UciAdapter | undefined;

  afterEach(async () => {
    await adapter?.dispose();
    adapter = undefined;
  });

  test('streams multipv info lines and reports a bestmove after stop', async () => {
    const lines: string[] = [];

    adapter = createAdapter({ onLine: (line) => lines.push(line) });

    await adapter.start();
    await adapter.setPositionAndGo('startpos');
    await waitFor(() => lines.some((line) => line.includes('multipv 1')));
    await adapter.stop();
    await waitFor(() => lines.some((line) => line.startsWith('bestmove ')));

    expect(lines.some((line) => line.includes('multipv 1'))).toBe(true);
    expect(lines.some((line) => line.includes('bestmove h2e2'))).toBe(true);
  });

  test('waits for uciok before configuring options and waiting for readyok', async () => {
    const eventLogPath = path.join(
      await fs.mkdtemp(path.join(os.tmpdir(), 'pikafish-uci-sequence-')),
      'events.log'
    );

    adapter = createAdapter({
      args: [fakeEnginePath, '--strict-handshake', `--event-log=${eventLogPath}`]
    });

    await adapter.start();

    const commands = (await fs.readFile(eventLogPath, 'utf8'))
      .split('\n')
      .filter((line) => line.startsWith('command:'));

    expect(commands).toEqual([
      'command:uci',
      'command:setoption name Threads value 1',
      'command:setoption name Hash value 16',
      'command:setoption name EvalFile value fake.nnue',
      'command:setoption name MultiPV value 2',
      'command:isready'
    ]);
  });

  test('rejects start and cleans up when readyok never arrives', async () => {
    const eventLogPath = path.join(
      await fs.mkdtemp(path.join(os.tmpdir(), 'pikafish-uci-timeout-')),
      'events.log'
    );

    adapter = createAdapter({
      args: [fakeEnginePath, '--withhold-readyok', `--event-log=${eventLogPath}`],
      readyTimeoutMs: 500
    });

    await expect(adapter.start()).rejects.toThrow(/readyok/i);
    await waitForEvent(eventLogPath, (events) => events.includes('quit') && events.includes('exit:0'));
  });
});

function createAdapter(overrides: Partial<ConstructorParameters<typeof UciAdapter>[0]> = {}) {
  return new UciAdapter({
    bin: process.execPath,
    args: [fakeEnginePath],
    workdir: path.dirname(fakeEnginePath),
    evalFile: 'fake.nnue',
    threads: 1,
    hashMb: 16,
    multipv: 2,
    onLine: () => {},
    ...overrides
  });
}

async function waitFor(predicate: () => boolean | Promise<boolean>, timeoutMs = 1000) {
  const startedAt = Date.now();

  while (Date.now() - startedAt < timeoutMs) {
    if (await predicate()) {
      return;
    }

    await new Promise((resolve) => setTimeout(resolve, 10));
  }

  throw new Error('Timed out waiting for fake engine output');
}

async function waitForEvent(eventLogPath: string, predicate: (events: string[]) => boolean) {
  await waitFor(() => readEvents(eventLogPath).then(predicate));
}

async function readEvents(eventLogPath: string) {
  try {
    return (await fs.readFile(eventLogPath, 'utf8')).trim().split('\n');
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
      return [];
    }

    throw error;
  }
}
