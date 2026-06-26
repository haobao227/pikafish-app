import { createHash } from 'node:crypto';
import { mkdtemp, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { buildAndroidReleaseManifest } from '../../src/appRelease/androidReleaseManifestBuilder.js';

describe('Android release manifest builder', () => {
  test('builds a manifest with APK size, sha256, metadata, release notes, and publish time', async () => {
    const apkBytes = Buffer.from([0x50, 0x4b, 0x03, 0x04, 0x2d, 0x61, 0x70, 0x6b]);
    const apkPath = await writeApk(apkBytes);

    const manifest = await buildAndroidReleaseManifest({
      apkPath,
      versionName: '0.1.1',
      versionCode: 2,
      apkUrl: 'https://download.example.test/pikafish-0.1.1.apk',
      forceUpdate: true,
      releaseNotes: ['Add update dialog', 'Fix menu polish'],
      publishedAt: '2026-06-26T20:00:00.000+08:00'
    });

    expect(manifest).toEqual({
      platform: 'android',
      versionName: '0.1.1',
      versionCode: 2,
      apkUrl: 'https://download.example.test/pikafish-0.1.1.apk',
      apkSizeBytes: apkBytes.byteLength,
      sha256: createHash('sha256').update(apkBytes).digest('hex'),
      forceUpdate: true,
      releaseNotes: ['Add update dialog', 'Fix menu polish'],
      publishedAt: '2026-06-26T20:00:00.000+08:00'
    });
  });

  test('rejects blank release notes', async () => {
    await expect(
      buildAndroidReleaseManifest({
        apkPath: await writeApk(Buffer.from('blank notes apk')),
        versionName: '0.1.1',
        versionCode: 2,
        apkUrl: 'https://download.example.test/pikafish-0.1.1.apk',
        forceUpdate: false,
        releaseNotes: [' ', '\n\t'],
        publishedAt: '2026-06-26T20:00:00.000+08:00'
      })
    ).rejects.toThrow('Release notes must contain at least one item');
  });

  test('trims release notes and filters empty entries', async () => {
    const manifest = await buildAndroidReleaseManifest({
      apkPath: await writeApk(Buffer.from('release notes apk')),
      versionName: '0.1.2',
      versionCode: 3,
      apkUrl: 'https://download.example.test/pikafish-0.1.2.apk',
      forceUpdate: false,
      releaseNotes: ['  Improve reconnect flow  ', '', ' \t ', 'Fix engine status label\n'],
      publishedAt: '2026-06-26T21:00:00.000+08:00'
    });

    expect(manifest.releaseNotes).toEqual(['Improve reconnect flow', 'Fix engine status label']);
  });
});

async function writeApk(contents: Buffer): Promise<string> {
  const root = await mkdtemp(join(tmpdir(), 'android-release-manifest-'));
  const apkPath = join(root, 'app-release.apk');
  await writeFile(apkPath, contents);
  return apkPath;
}
