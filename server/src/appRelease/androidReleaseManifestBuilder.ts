import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';

import {
  parseAppReleaseManifest,
  type AppReleaseManifest
} from './appReleaseManifest.js';

export interface BuildAndroidReleaseManifestInput {
  apkPath: string;
  versionName: string;
  versionCode: number;
  apkUrl: string;
  forceUpdate: boolean;
  releaseNotes: string[];
  publishedAt: string;
}

export async function buildAndroidReleaseManifest(
  input: BuildAndroidReleaseManifestInput
): Promise<AppReleaseManifest> {
  const apk = await readFile(input.apkPath);
  const releaseNotes = input.releaseNotes.map((note) => note.trim()).filter(Boolean);

  if (releaseNotes.length === 0) {
    throw new Error('Release notes must contain at least one item');
  }

  return parseAppReleaseManifest({
    platform: 'android',
    versionName: input.versionName,
    versionCode: input.versionCode,
    apkUrl: input.apkUrl,
    apkSizeBytes: apk.byteLength,
    sha256: createHash('sha256').update(apk).digest('hex'),
    forceUpdate: input.forceUpdate,
    releaseNotes,
    publishedAt: input.publishedAt
  });
}
