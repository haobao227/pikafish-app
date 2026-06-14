import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

import { afterEach, beforeEach, describe, expect, test } from 'vitest';

import { loadEnv } from '../../src/config/env.js';
import { runDeploymentPreflight } from '../../src/deploy/preflight.js';

describe('deployment preflight', () => {
  let tempDir: string;

  beforeEach(async () => {
    tempDir = await mkdtemp(path.join(os.tmpdir(), 'pikafish-preflight-'));
  });

  afterEach(async () => {
    await rm(tempDir, { force: true, recursive: true });
  });

  test('passes when required engine files and limits are configured', async () => {
    const bin = path.join(tempDir, 'pikafish-avx2.exe');
    const evalFile = path.join(tempDir, 'pikafish.nnue');
    await writeFile(bin, '');
    await writeFile(evalFile, '');

    const report = await runDeploymentPreflight(
      loadEnv({
        NODE_ENV: 'production',
        PORT: '8787',
        ACCESS_KEY: 'private-test-key',
        ADMIN_TOKEN: 'private-admin-key',
        PIKAFISH_BIN: bin,
        PIKAFISH_WORKDIR: tempDir,
        PIKAFISH_EVALFILE: evalFile,
        MAX_WS_CONNECTIONS: '8',
        WS_RATE_LIMIT_MAX_MESSAGES: '60',
        WS_RATE_LIMIT_WINDOW_MS: '10000'
      })
    );

    expect(report.ok).toBe(true);
    expect(report.checks).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ name: 'pikafish_bin', ok: true }),
        expect.objectContaining({ name: 'pikafish_workdir', ok: true }),
        expect.objectContaining({ name: 'pikafish_evalfile', ok: true }),
        expect.objectContaining({ name: 'runtime_limits', ok: true })
      ])
    );
  });

  test('fails with clear checks when engine files are missing', async () => {
    const report = await runDeploymentPreflight(
      loadEnv({
        NODE_ENV: 'production',
        ACCESS_KEY: 'private-test-key',
        ADMIN_TOKEN: 'private-admin-key',
        PIKAFISH_BIN: path.join(tempDir, 'missing.exe'),
        PIKAFISH_WORKDIR: tempDir,
        PIKAFISH_EVALFILE: path.join(tempDir, 'missing.nnue')
      })
    );

    expect(report.ok).toBe(false);
    expect(report.checks).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          name: 'pikafish_bin',
          ok: false,
          message: expect.stringContaining('missing.exe')
        }),
        expect.objectContaining({
          name: 'pikafish_evalfile',
          ok: false,
          message: expect.stringContaining('missing.nnue')
        })
      ])
    );
  });
});
