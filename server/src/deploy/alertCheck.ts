import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';

export interface AlertThresholds {
  activeConnectionsWarn: number;
  engineActiveWarn: number;
  engineQueueWarn: number;
  engineRejectedWarn: number;
}

export interface AlertStatusSnapshot {
  connections?: {
    active?: number;
  };
  engine?: {
    active?: number;
    max?: number;
    queued?: number;
    rejected?: number;
  };
}

export interface AlertEvaluation {
  ok: boolean;
  warnings: string[];
}

export interface AlertCheckReport extends AlertEvaluation {
  snapshot?: AlertStatusSnapshot;
  error?: string;
}

export interface AlertState {
  engineRejected?: number;
  checkedAt?: string;
}

export interface AlertCheckOptions {
  baseUrl: string;
  accessKey: string;
  timeoutMs: number;
  stateFile?: string;
  thresholds: AlertThresholds;
}

export function evaluateAlertStatus(
  snapshot: AlertStatusSnapshot,
  thresholds: AlertThresholds,
  previousState?: AlertState
): AlertEvaluation {
  const warnings: string[] = [];

  addWarning(
    warnings,
    'active connections',
    snapshot.connections?.active,
    thresholds.activeConnectionsWarn
  );
  addWarning(warnings, 'engine active', snapshot.engine?.active, thresholds.engineActiveWarn);
  addWarning(warnings, 'engine queue', snapshot.engine?.queued, thresholds.engineQueueWarn);
  addRejectedDeltaWarning(warnings, snapshot.engine?.rejected, previousState, thresholds);

  return {
    ok: warnings.length === 0,
    warnings
  };
}

export async function runAlertCheck(options: AlertCheckOptions): Promise<AlertCheckReport> {
  try {
    const snapshot = await fetchStatusSnapshot(options);
    const previousState = await readAlertState(options.stateFile);
    const evaluation = evaluateAlertStatus(snapshot, options.thresholds, previousState);
    await writeAlertState(options.stateFile, snapshot);
    return {
      ...evaluation,
      snapshot
    };
  } catch (error) {
    return {
      ok: false,
      warnings: [formatError(error)],
      error: formatError(error)
    };
  }
}

async function readAlertState(stateFile: string | undefined): Promise<AlertState | undefined> {
  if (stateFile === undefined) {
    return undefined;
  }

  try {
    return JSON.parse(await readFile(stateFile, 'utf8')) as AlertState;
  } catch (error) {
    if (isNotFoundError(error)) {
      return undefined;
    }

    throw error;
  }
}

async function writeAlertState(
  stateFile: string | undefined,
  snapshot: AlertStatusSnapshot
): Promise<void> {
  if (stateFile === undefined) {
    return;
  }

  await mkdir(path.dirname(stateFile), { recursive: true });
  await writeFile(
    stateFile,
    JSON.stringify(
      {
        engineRejected: snapshot.engine?.rejected,
        checkedAt: new Date().toISOString()
      },
      null,
      2
    ),
    'utf8'
  );
}

async function fetchStatusSnapshot(options: AlertCheckOptions): Promise<AlertStatusSnapshot> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), options.timeoutMs);

  try {
    const response = await fetch(`${trimTrailingSlash(options.baseUrl)}/status`, {
      headers: { 'x-access-key': options.accessKey },
      signal: controller.signal
    });
    const body = await response.text();

    if (!response.ok) {
      throw new Error(`status probe failed with ${response.status}: ${body}`);
    }

    return JSON.parse(body) as AlertStatusSnapshot;
  } finally {
    clearTimeout(timer);
  }
}

function addWarning(
  warnings: string[],
  label: string,
  value: number | undefined,
  threshold: number
): void {
  if (value === undefined || !Number.isFinite(value) || value < threshold) {
    return;
  }

  warnings.push(`${label} ${value} >= ${threshold}`);
}

function addRejectedDeltaWarning(
  warnings: string[],
  rejected: number | undefined,
  previousState: AlertState | undefined,
  thresholds: AlertThresholds
): void {
  if (
    rejected === undefined ||
    !Number.isFinite(rejected) ||
    previousState?.engineRejected === undefined ||
    !Number.isFinite(previousState.engineRejected)
  ) {
    return;
  }

  addWarning(
    warnings,
    'engine rejected delta',
    Math.max(0, rejected - previousState.engineRejected),
    thresholds.engineRejectedWarn
  );
}

function trimTrailingSlash(value: string): string {
  return value.endsWith('/') ? value.slice(0, -1) : value;
}

function formatError(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

function isNotFoundError(error: unknown): boolean {
  return (
    typeof error === 'object' &&
    error !== null &&
    'code' in error &&
    error.code === 'ENOENT'
  );
}
