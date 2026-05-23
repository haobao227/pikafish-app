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

    adapter = new UciAdapter({
      bin: process.execPath,
      args: [fakeEnginePath],
      workdir: path.dirname(fakeEnginePath),
      evalFile: 'fake.nnue',
      threads: 1,
      hashMb: 16,
      multipv: 2,
      onLine: (line) => lines.push(line)
    });

    await adapter.start();
    await adapter.setPositionAndGo('startpos');
    await waitFor(() => lines.some((line) => line.includes('multipv 1')));
    await adapter.stop();
    await waitFor(() => lines.some((line) => line.startsWith('bestmove ')));

    expect(lines.some((line) => line.includes('multipv 1'))).toBe(true);
    expect(lines.some((line) => line.includes('bestmove h2e2'))).toBe(true);
  });
});

async function waitFor(predicate: () => boolean, timeoutMs = 1000) {
  const startedAt = Date.now();

  while (Date.now() - startedAt < timeoutMs) {
    if (predicate()) {
      return;
    }

    await new Promise((resolve) => setTimeout(resolve, 10));
  }

  throw new Error('Timed out waiting for fake engine output');
}
