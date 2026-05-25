import { constants } from 'node:fs';
import { access, stat } from 'node:fs/promises';

import type { AppEnv } from '../config/env.js';

export interface PreflightCheck {
  name: string;
  ok: boolean;
  message: string;
}

export interface PreflightReport {
  ok: boolean;
  checks: PreflightCheck[];
}

export async function runDeploymentPreflight(env: AppEnv): Promise<PreflightReport> {
  const checks = [
    await checkFile('pikafish_bin', env.PIKAFISH_BIN),
    await checkDirectory('pikafish_workdir', env.PIKAFISH_WORKDIR),
    await checkFile('pikafish_evalfile', env.PIKAFISH_EVALFILE),
    checkRuntimeLimits(env),
    checkAccessKey(env)
  ];

  return {
    ok: checks.every((check) => check.ok),
    checks
  };
}

async function checkFile(name: string, filePath: string): Promise<PreflightCheck> {
  try {
    const stats = await stat(filePath);
    if (!stats.isFile()) {
      return { name, ok: false, message: `${filePath} is not a file` };
    }
    await access(filePath, constants.R_OK);
    return { name, ok: true, message: `${filePath} is readable` };
  } catch (error) {
    return {
      name,
      ok: false,
      message: `${filePath} is not readable: ${formatError(error)}`
    };
  }
}

async function checkDirectory(name: string, directoryPath: string): Promise<PreflightCheck> {
  try {
    const stats = await stat(directoryPath);
    if (!stats.isDirectory()) {
      return { name, ok: false, message: `${directoryPath} is not a directory` };
    }
    await access(directoryPath, constants.R_OK);
    return { name, ok: true, message: `${directoryPath} is readable` };
  } catch (error) {
    return {
      name,
      ok: false,
      message: `${directoryPath} is not readable: ${formatError(error)}`
    };
  }
}

function checkRuntimeLimits(env: AppEnv): PreflightCheck {
  return {
    name: 'runtime_limits',
    ok: true,
    message:
      `maxConnections=${env.MAX_WS_CONNECTIONS}, ` +
      `rateLimit=${env.WS_RATE_LIMIT_MAX_MESSAGES}/${env.WS_RATE_LIMIT_WINDOW_MS}ms, ` +
      `engineProcesses=${env.MAX_ENGINE_PROCESSES}, ` +
      `engineQueue=${env.MAX_ENGINE_QUEUE}/${env.ENGINE_QUEUE_TIMEOUT_MS}ms`
  };
}

function checkAccessKey(env: AppEnv): PreflightCheck {
  const ok = env.NODE_ENV !== 'production' || env.ACCESS_KEY !== 'change-me';
  return {
    name: 'access_key',
    ok,
    message: ok ? 'ACCESS_KEY is configured' : 'ACCESS_KEY must not be change-me in production'
  };
}

function formatError(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}
