import { readFile } from 'node:fs/promises';
import { join } from 'node:path';

import { z } from 'zod';

const appReleasePlatformSchema = z.literal('android');

const appReleaseManifestSchema = z.object({
  platform: appReleasePlatformSchema,
  versionName: z.string().min(1),
  versionCode: z.number().int().positive(),
  apkUrl: z.string().url(),
  apkSizeBytes: z.number().int().nonnegative(),
  sha256: z.string().regex(/^[0-9a-f]{64}$/).optional(),
  forceUpdate: z.boolean().default(false),
  releaseNotes: z.array(z.string().min(1)).default([]),
  publishedAt: z.string().min(1)
});

export type AppReleasePlatform = z.infer<typeof appReleasePlatformSchema>;
export type AppReleaseManifest = z.infer<typeof appReleaseManifestSchema>;

export type AppReleaseManifestErrorCode = 'release_not_configured' | 'release_manifest_invalid';

export class AppReleaseManifestError extends Error {
  constructor(
    public readonly code: AppReleaseManifestErrorCode,
    message: string
  ) {
    super(message);
    this.name = 'AppReleaseManifestError';
  }
}

export function parseAppReleaseManifest(value: unknown): AppReleaseManifest {
  const result = appReleaseManifestSchema.safeParse(value);
  if (!result.success) {
    throw new AppReleaseManifestError(
      'release_manifest_invalid',
      'App release manifest is invalid'
    );
  }

  return result.data;
}

export async function loadAppReleaseManifest(
  root: string,
  platform: AppReleasePlatform
): Promise<AppReleaseManifest> {
  let raw: string;
  try {
    raw = await readFile(join(root, `${platform}-latest.json`), 'utf8');
  } catch (error) {
    if (isNodeError(error) && error.code === 'ENOENT') {
      throw new AppReleaseManifestError(
        'release_not_configured',
        'App release manifest is not configured'
      );
    }
    throw error;
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new AppReleaseManifestError(
      'release_manifest_invalid',
      'App release manifest is invalid'
    );
  }

  return parseAppReleaseManifest(parsed);
}

function isNodeError(error: unknown): error is NodeJS.ErrnoException {
  return error instanceof Error && 'code' in error;
}
