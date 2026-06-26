import { mkdir, writeFile } from 'node:fs/promises';
import { dirname } from 'node:path';
import { pathToFileURL } from 'node:url';

import { buildAndroidReleaseManifest } from './androidReleaseManifestBuilder.js';

const defaultOutputPath = 'data/app-release/android-latest.json';

interface RawArguments {
  apkPath?: string;
  apkUrl?: string;
  versionName?: string;
  versionCode?: string;
  releaseNotes: string[];
  outputPath?: string;
  publishedAt?: string;
  forceUpdate: boolean;
}

interface ParsedArguments {
  apkPath: string;
  apkUrl: string;
  versionName: string;
  versionCode: number;
  releaseNotes: string[];
  outputPath: string;
  publishedAt: string;
  forceUpdate: boolean;
}

export interface RunCreateAndroidReleaseManifestCliOptions {
  argv?: string[];
  now?: Date;
  writeLine?: (message: string) => void;
  writeError?: (message: string) => void;
}

class CliArgumentError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'CliArgumentError';
  }
}

export async function runCreateAndroidReleaseManifestCli(
  options: RunCreateAndroidReleaseManifestCliOptions = {}
): Promise<number> {
  const writeLine = options.writeLine ?? console.log;
  const writeError = options.writeError ?? console.error;

  try {
    const args = parseArguments(options.argv ?? process.argv.slice(2), options.now ?? new Date());
    const manifest = await buildAndroidReleaseManifest({
      apkPath: args.apkPath,
      versionName: args.versionName,
      versionCode: args.versionCode,
      apkUrl: args.apkUrl,
      forceUpdate: args.forceUpdate,
      releaseNotes: args.releaseNotes,
      publishedAt: args.publishedAt
    });

    await mkdir(dirname(args.outputPath), { recursive: true });
    await writeFile(args.outputPath, `${JSON.stringify(manifest, null, 2)}\n`);
    writeLine(`Android release manifest written: ${args.outputPath}`);
    return 0;
  } catch (error) {
    writeError(error instanceof Error ? error.message : String(error));
    return 1;
  }
}

function parseArguments(argv: string[], now: Date): ParsedArguments {
  const raw: RawArguments = {
    releaseNotes: [],
    forceUpdate: false
  };

  for (let index = 0; index < argv.length; index += 1) {
    const argument = argv[index];

    if (!argument.startsWith('--')) {
      throw new CliArgumentError(`Unexpected argument: ${argument}`);
    }

    const { name, value: inlineValue } = splitArgument(argument);

    switch (name) {
      case '--apk': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.apkPath = parsed.value;
        index = parsed.index;
        break;
      }
      case '--apk-url': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.apkUrl = parsed.value;
        index = parsed.index;
        break;
      }
      case '--version-name': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.versionName = parsed.value;
        index = parsed.index;
        break;
      }
      case '--version-code': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.versionCode = parsed.value;
        index = parsed.index;
        break;
      }
      case '--note': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.releaseNotes.push(parsed.value);
        index = parsed.index;
        break;
      }
      case '--output': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.outputPath = parsed.value;
        index = parsed.index;
        break;
      }
      case '--published-at': {
        const parsed = readArgumentValue(argv, index, name, inlineValue);
        raw.publishedAt = parsed.value;
        index = parsed.index;
        break;
      }
      case '--force-update':
        if (inlineValue !== undefined) {
          throw new CliArgumentError('Unexpected value for flag: --force-update');
        }
        raw.forceUpdate = true;
        break;
      default:
        throw new CliArgumentError(`Unknown argument: ${name}`);
    }
  }

  if (raw.releaseNotes.length === 0) {
    throw new CliArgumentError('Missing required argument: --note');
  }

  return {
    apkPath: requireArgument(raw.apkPath, '--apk'),
    apkUrl: requireArgument(raw.apkUrl, '--apk-url'),
    versionName: requireArgument(raw.versionName, '--version-name'),
    versionCode: parseVersionCode(requireArgument(raw.versionCode, '--version-code')),
    releaseNotes: raw.releaseNotes,
    outputPath: raw.outputPath ?? defaultOutputPath,
    publishedAt: raw.publishedAt ?? now.toISOString(),
    forceUpdate: raw.forceUpdate
  };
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

function parseVersionCode(value: string): number {
  const versionCode = Number(value);

  if (!Number.isSafeInteger(versionCode) || versionCode <= 0) {
    throw new CliArgumentError('Invalid value for argument: --version-code must be a positive integer');
  }

  return versionCode;
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exitCode = await runCreateAndroidReleaseManifestCli();
}
