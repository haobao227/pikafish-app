import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

import { afterEach, describe, expect, test, vi } from 'vitest';

import { evaluateAlertStatus, runAlertCheck } from '../../src/deploy/alertCheck.js';
import { runAlertCheckCli } from '../../src/deploy/alertCheckCli.js';

afterEach(() => {
  vi.unstubAllGlobals();
});

describe('deployment alert checks', () => {
  test('passes when runtime and engine values stay below warning thresholds', () => {
    const report = evaluateAlertStatus(
      {
        connections: { active: 12 },
        engine: { active: 1, max: 3, queued: 0, rejected: 0 }
      },
      {
        activeConnectionsWarn: 30,
        engineActiveWarn: 3,
        engineQueueWarn: 5,
        engineRejectedWarn: 1
      }
    );

    expect(report).toEqual({ ok: true, warnings: [] });
  });

  test('returns actionable warnings when thresholds are reached', () => {
    const report = evaluateAlertStatus(
      {
        connections: { active: 31 },
        engine: { active: 3, max: 3, queued: 6, rejected: 2 }
      },
      {
        activeConnectionsWarn: 30,
        engineActiveWarn: 3,
        engineQueueWarn: 5,
        engineRejectedWarn: 1
      }
    );

    expect(report.ok).toBe(false);
    expect(report.warnings).toEqual([
      'active connections 31 >= 30',
      'engine active 3 >= 3',
      'engine queue 6 >= 5'
    ]);
  });

  test('checks available fields without requiring an engine snapshot', () => {
    const report = evaluateAlertStatus(
      {
        connections: { active: 31 }
      },
      {
        activeConnectionsWarn: 30,
        engineActiveWarn: 3,
        engineQueueWarn: 5,
        engineRejectedWarn: 1
      }
    );

    expect(report).toEqual({
      ok: false,
      warnings: ['active connections 31 >= 30']
    });
  });

  test('does not alert on historical rejected counts before a baseline exists', () => {
    const report = evaluateAlertStatus(
      {
        connections: { active: 0 },
        engine: { active: 0, max: 3, queued: 0, rejected: 9 }
      },
      {
        activeConnectionsWarn: 30,
        engineActiveWarn: 3,
        engineQueueWarn: 5,
        engineRejectedWarn: 1
      }
    );

    expect(report).toEqual({ ok: true, warnings: [] });
  });

  test('compares rejected counts against the previous alert state and writes a new baseline', async () => {
    const tempDir = await mkdtemp(path.join(os.tmpdir(), 'pikafish-alert-'));
    const stateFile = path.join(tempDir, 'state.json');
    await writeFile(stateFile, JSON.stringify({ engineRejected: 4 }), 'utf8');
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => {
        return new Response(
          JSON.stringify({
            connections: { active: 0 },
            engine: { active: 1, max: 3, queued: 0, rejected: 6 }
          }),
          { status: 200 }
        );
      })
    );

    try {
      const report = await runAlertCheck({
        baseUrl: 'http://127.0.0.1:8787',
        accessKey: 'secret-key',
        timeoutMs: 1000,
        stateFile,
        thresholds: {
          activeConnectionsWarn: 30,
          engineActiveWarn: 3,
          engineQueueWarn: 5,
          engineRejectedWarn: 1
        }
      });

      expect(report.ok).toBe(false);
      expect(report.warnings).toEqual(['engine rejected delta 2 >= 1']);
      expect(JSON.parse(await readFile(stateFile, 'utf8'))).toMatchObject({
        engineRejected: 6
      });
    } finally {
      await rm(tempDir, { recursive: true, force: true });
    }
  });

  test('returns CLI exit code 2 when an alert threshold is reached', async () => {
    const tempDir = await mkdtemp(path.join(os.tmpdir(), 'pikafish-alert-cli-'));
    const output: string[] = [];
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => {
        return new Response(
          JSON.stringify({
            connections: { active: 2 },
            engine: { active: 0, max: 3, queued: 0, rejected: 0 }
          }),
          { status: 200 }
        );
      })
    );

    try {
      const exitCode = await runAlertCheckCli(
        {
          NODE_ENV: 'test',
          ACCESS_KEY: 'secret-key',
          SERVER_BASE_URL: 'http://127.0.0.1:8787',
          ALERT_ACTIVE_CONNECTIONS_WARN: '1',
          ALERT_STATE_FILE: path.join(tempDir, 'state.json')
        },
        (line) => output.push(line)
      );

      expect(exitCode).toBe(2);
      expect(JSON.parse(output[0] ?? '{}')).toMatchObject({
        ok: false,
        warnings: ['active connections 2 >= 1']
      });
    } finally {
      await rm(tempDir, { recursive: true, force: true });
    }
  });
});
