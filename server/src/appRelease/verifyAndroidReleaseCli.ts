import { pathToFileURL } from 'node:url';

import { parseAppReleaseManifest } from './appReleaseManifest.js';

export interface VerifyAndroidReleaseOptions {
  releaseEndpoint: string;
  minimumVersionCode?: number;
}

export interface VerifyAndroidReleaseResult {
  versionName: string;
  versionCode: number;
  apkUrl: string;
  apkReachable: true;
}

interface RawArguments {
  endpoint?: string;
  minimumVersionCode?: string;
}

interface ParsedArguments {
  endpoint: string;
  minimumVersionCode?: number;
}

export interface RunVerifyAndroidReleaseCliOptions {
  argv?: string[];
  writeLine?: (message: string) => void;
  writeError?: (message: string) => void;
}

class CliArgumentError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'CliArgumentError';
  }
}

export async function verifyAndroidRelease(
  options: VerifyAndroidReleaseOptions
): Promise<VerifyAndroidReleaseResult> {
  let response: Response;
  try {
    response = await fetch(options.releaseEndpoint);
  } catch (error) {
    throw new Error(
      `Release endpoint request failed: ${options.releaseEndpoint} (${formatErrorMessage(error)})`
    );
  }

  if (!response.ok) {
    throw new Error(
      `Release endpoint is not reachable: ${options.releaseEndpoint} returned ${response.status}`
    );
  }

  let payload: unknown;
  try {
    payload = await response.json();
  } catch {
    throw new Error('Release endpoint did not return valid JSON');
  }

  const releasePayload = readReleasePayload(payload);
  const release = parseAppReleaseManifest(releasePayload);

  if (
    options.minimumVersionCode !== undefined &&
    release.versionCode <= options.minimumVersionCode
  ) {
    throw new Error(
      `Release versionCode ${release.versionCode} must be greater than minimum ${options.minimumVersionCode}`
    );
  }

  let apkResponse: Response;
  try {
    apkResponse = await fetch(release.apkUrl, { method: 'HEAD' });
  } catch (error) {
    throw new Error(`APK URL request failed: ${release.apkUrl} (${formatErrorMessage(error)})`);
  }

  if (!apkResponse.ok) {
    throw new Error(`APK URL is not reachable: ${release.apkUrl} returned ${apkResponse.status}`);
  }

  return {
    versionName: release.versionName,
    versionCode: release.versionCode,
    apkUrl: release.apkUrl,
    apkReachable: true
  };
}

export async function runVerifyAndroidReleaseCli(
  options: RunVerifyAndroidReleaseCliOptions = {}
): Promise<number> {
  const writeLine = options.writeLine ?? console.log;
  const writeError = options.writeError ?? console.error;

  try {
    const args = parseArguments(options.argv ?? process.argv.slice(2));
    const release = await verifyAndroidRelease({
      releaseEndpoint: args.endpoint,
      minimumVersionCode: args.minimumVersionCode
    });

    writeLine(`Android release ok: v${release.versionName} (${release.versionCode})`);
    writeLine(`APK: ${release.apkUrl}`);
    return 0;
  } catch (error) {
    writeError(error instanceof Error ? error.message : String(error));
    return 1;
  }
}

function readReleasePayload(payload: unknown): unknown {
  if (!isRecord(payload) || payload.ok !== true || !('release' in payload)) {
    throw new Error('Release endpoint response must be { ok: true, release: ... }');
  }

  return payload.release;
}

function parseArguments(argv: string[]): ParsedArguments {
  const raw: RawArguments = {};

  for (let index = 0; index < argv.length; index += 1) {
    const argument = argv[index];

    if (!argument.startsWith('--')) {
      throw new CliArgumentError(`Unexpected argument: ${argument}`);
    }

    const { name, value: inlineValue } = splitArgument(argument);

    switch (name) {
      case '--endpoint': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.endpoint = parsed.value;
        index = parsed.index;
        break;
      }
      case '--minimum-version-code': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.minimumVersionCode = parsed.value;
        index = parsed.index;
        break;
      }
      default:
        throw new CliArgumentError(`Unknown argument: ${name}`);
    }
  }

  const parsed: ParsedArguments = {
    endpoint: requireArgument(raw.endpoint, '--endpoint')
  };

  if (raw.minimumVersionCode !== undefined) {
    parsed.minimumVersionCode = parseMinimumVersionCode(raw.minimumVersionCode);
  }

  return parsed;
}

function splitArgument(argument: string): { name: string; value?: string } {
  const separatorIndex = argument.indexOf('=');

  if (separatorIndex === -1) {
    return { name: argument };
  }

  return {
    name: argument.slice(0, separatorIndex),
    value: argument.slice(separatorIndex + 1)
  };
}

function readArgumentValue(
  argv: string[],
  index: number,
  name: string,
  inlineValue: string | undefined
): { value: string; index: number } {
  if (inlineValue !== undefined) {
    if (inlineValue.length === 0) {
      throw new CliArgumentError(`Missing value for argument: ${name}`);
    }

    return { value: inlineValue, index };
  }

  const value = argv[index + 1];

  if (value === undefined || value.startsWith('--')) {
    throw new CliArgumentError(`Missing value for argument: ${name}`);
  }

  return { value, index: index + 1 };
}

function requireArgument(value: string | undefined, name: string): string {
  if (value === undefined) {
    throw new CliArgumentError(`Missing required argument: ${name}`);
  }

  if (value.trim().length === 0) {
    throw new CliArgumentError(`Missing value for argument: ${name}`);
  }

  return value;
}

function parseMinimumVersionCode(value: string): number {
  const trimmedValue = value.trim();

  if (trimmedValue.length === 0) {
    throw new CliArgumentError('Missing value for argument: --minimum-version-code');
  }

  if (!/^[0-9]+$/.test(trimmedValue)) {
    throw new CliArgumentError(
      'Invalid value for argument: --minimum-version-code must be a non-negative decimal integer'
    );
  }

  const minimumVersionCode = Number(trimmedValue);

  if (!Number.isSafeInteger(minimumVersionCode)) {
    throw new CliArgumentError(
      'Invalid value for argument: --minimum-version-code must be a non-negative decimal integer'
    );
  }

  return minimumVersionCode;
}

function formatErrorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null;
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exitCode = await runVerifyAndroidReleaseCli();
}
