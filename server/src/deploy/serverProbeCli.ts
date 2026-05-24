import 'dotenv/config';

import { loadEnv } from '../config/env.js';
import { probeServer } from './serverProbe.js';

const env = loadEnv();
const baseUrl = process.env.SERVER_BASE_URL ?? `http://127.0.0.1:${env.PORT}`;
const timeoutMs = Number(process.env.PROBE_TIMEOUT_MS ?? 5000);
const report = await probeServer({
  baseUrl,
  accessKey: env.ACCESS_KEY,
  timeoutMs
});

console.log(JSON.stringify(report, null, 2));

if (!report.ok) {
  process.exitCode = 1;
}
