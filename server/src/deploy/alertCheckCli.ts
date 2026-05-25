import 'dotenv/config';

import { pathToFileURL } from 'node:url';

import { loadEnv } from '../config/env.js';
import { runAlertCheck } from './alertCheck.js';

export async function runAlertCheckCli(
  envVars: NodeJS.ProcessEnv = process.env,
  writeLine: (line: string) => void = console.log
): Promise<number> {
  const env = loadEnv(envVars);
  const report = await runAlertCheck({
    baseUrl: env.SERVER_BASE_URL ?? `http://127.0.0.1:${env.PORT}`,
    accessKey: env.ACCESS_KEY,
    timeoutMs: env.PROBE_TIMEOUT_MS,
    stateFile: env.ALERT_STATE_FILE,
    thresholds: {
      activeConnectionsWarn: env.ALERT_ACTIVE_CONNECTIONS_WARN,
      engineActiveWarn: env.ALERT_ENGINE_ACTIVE_WARN,
      engineQueueWarn: env.ALERT_ENGINE_QUEUE_WARN,
      engineRejectedWarn: env.ALERT_ENGINE_REJECTED_WARN
    }
  });

  writeLine(JSON.stringify(report, null, 2));
  return report.ok ? 0 : 2;
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exitCode = await runAlertCheckCli();
}
