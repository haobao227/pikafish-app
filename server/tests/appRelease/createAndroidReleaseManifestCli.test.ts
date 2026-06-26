import { createHash } from 'node:crypto';
import { spawn } from 'node:child_process';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { afterEach, describe, expect, test } from 'vitest';

const require = createRequire(import.meta.url);
const tsxCliPath = require.resolve('tsx/cli');
const serverRoot = fileURLToPath(new URL('../../', import.meta.url));
const cliPath = join(serverRoot, 'src', 'appRelease', 'createAndroidReleaseManifestCli.ts');

const tempRoots: string[] = [];

afterEach(async () => {
  await Promise.all(tempRoots.splice(0).map((root) => rm(root, { recursive: true, force: true })));
});

describe('createAndroidReleaseManifestCli', () => {
  test('writes a JSON manifest with version code, release notes, and APK sha256', async () => {
    const root = await createTempRoot();
    const apkBytes = Buffer.from('apk bytes for release manifest cli');
    const apkPath = join(root, 'app-release.apk');
    const outputPath = join(root, 'data', 'app-release', 'android-latest.json');
    await writeFile(apkPath, apkBytes);

    const result = await runCli([
      '--apk',
      apkPath,
      '--apk-url',
      'https://download.example.test/android/pikafish-release.apk',
      '--version-name',
      '0.1.1',
      '--version-code',
      '2',
      '--note',
      'Add release manifest CLI',
      '--note',
      'Fix update prompt',
      '--published-at',
      '2026-06-26T20:00:00.000+08:00',
      '--output',
      outputPath
    ]);

    expect(result.exitCode).toBe(0);
    expect(result.stderr).toBe('');
    expect(result.stdout.trim()).toBe(`Android release manifest written: ${outputPath}`);

    const manifest = JSON.parse(await readFile(outputPath, 'utf8'));
    expect(manifest.versionCode).toBe(2);
    expect(manifest.releaseNotes).toEqual(['Add release manifest CLI', 'Fix update prompt']);
    expect(manifest.sha256).toBe(createHash('sha256').update(apkBytes).digest('hex'));
  });

  test('exits non-zero with a clear error when required arguments are missing', async () => {
    const result = await runCli([]);

    expect(result.exitCode).toBe(1);
    expect(result.stderr).toContain('Missing required argument');
  });

  test('writes forceUpdate true when --force-update is provided', async () => {
    const root = await createTempRoot();
    const apkPath = join(root, 'app-release.apk');
    const outputPath = join(root, 'android-latest.json');
    await writeFile(apkPath, Buffer.from('apk bytes for force update'));

    const result = await runCli([
      '--apk',
      apkPath,
      '--apk-url',
      'https://download.example.test/android/pikafish-release.apk',
      '--version-name',
      '0.1.2',
      '--version-code',
      '3',
      '--note',
      'Force update release',
      '--output',
      outputPath,
      '--force-update'
    ]);

    expect(result.exitCode).toBe(0);

    const manifest = JSON.parse(await readFile(outputPath, 'utf8'));
    expect(manifest.forceUpdate).toBe(true);
  });
});

async function createTempRoot(): Promise<string> {
  const root = await mkdtemp(join(tmpdir(), 'android-release-manifest-cli-'));
  tempRoots.push(root);
  return root;
}

function runCli(args: string[]): Promise<{ exitCode: number | null; stdout: string; stderr: string }> {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [tsxCliPath, cliPath, ...args], {
      cwd: serverRoot,
      stdio: ['ignore', 'pipe', 'pipe']
    });

    let stdout = '';
    let stderr = '';

    child.stdout.setEncoding('utf8');
    child.stdout.on('data', (chunk: string) => {
      stdout += chunk;
    });

    child.stderr.setEncoding('utf8');
    child.stderr.on('data', (chunk: string) => {
      stderr += chunk;
    });

    child.on('error', reject);
    child.on('close', (exitCode) => {
      resolve({ exitCode, stdout, stderr });
    });
  });
}
