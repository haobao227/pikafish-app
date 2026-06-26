import { describe, expect, test } from 'vitest';

import {
  AppReleaseManifestError,
  parseAppReleaseManifest
} from '../../src/appRelease/appReleaseManifest.js';

describe('app release manifest parsing', () => {
  test('parses a valid Android release manifest', () => {
    const manifest = parseAppReleaseManifest({
      platform: 'android',
      versionName: '0.1.1',
      versionCode: 2,
      apkUrl: 'https://download.example.test/pikafish-0.1.1.apk',
      apkSizeBytes: 35000000,
      sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      forceUpdate: false,
      releaseNotes: ['Add update dialog', 'Fix menu polish'],
      publishedAt: '2026-06-24T12:00:00.000+08:00'
    });

    expect(manifest.versionCode).toBe(2);
    expect(manifest.releaseNotes).toEqual(['Add update dialog', 'Fix menu polish']);
  });

  test('rejects invalid release manifests', () => {
    let error: unknown;
    try {
      parseAppReleaseManifest({
        platform: 'android',
        versionName: '0.1.1',
        versionCode: 0,
        apkUrl: 'not-a-url',
        apkSizeBytes: 35000000,
        publishedAt: '2026-06-24T12:00:00.000+08:00'
      });
    } catch (caught) {
      error = caught;
    }

    expect(error).toBeInstanceOf(AppReleaseManifestError);
    expect(error).toMatchObject({
      code: 'release_manifest_invalid',
      message: 'App release manifest is invalid'
    });
  });
});
