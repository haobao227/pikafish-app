import 'dotenv/config';

import { loadEnv } from '../config/env.js';
import { runDeploymentPreflight } from './preflight.js';

const report = await runDeploymentPreflight(loadEnv());

for (const check of report.checks) {
  const mark = check.ok ? 'OK' : 'FAIL';
  console.log(`[${mark}] ${check.name}: ${check.message}`);
}

if (!report.ok) {
  process.exitCode = 1;
}
