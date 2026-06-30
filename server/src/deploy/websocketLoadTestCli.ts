import 'dotenv/config';

import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { runWebSocketLoadTest, type WebSocketLoadTestOptions } from './websocketLoadTest.js';

const defaultFen =
  'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1';

export function parseWebSocketLoadTestCliOptions(
  argv: string[],
  env: NodeJS.ProcessEnv = process.env
): WebSocketLoadTestOptions {
  const args = parseArgs(argv);
  const userKey = getOption(args, 'user-key') ?? env.WS_LOAD_USER_KEY;
  const accessKey = getOption(args, 'access-key') ?? env.WS_LOAD_ACCESS_KEY ?? env.ACCESS_KEY;
  const auth =
    userKey !== undefined
      ? { field: 'userKey' as const, value: userKey }
      : { field: 'accessKey' as const, value: accessKey ?? 'change-me' };

  return {
    url: resolveWebSocketUrl(args, env),
    auth,
    fen: getOption(args, 'fen') ?? env.WS_LOAD_FEN ?? defaultFen,
    multipv: readMultiPv(args, env),
    clients: readPositiveInteger(args, env, 'clients', 'WS_LOAD_CLIENTS', 3),
    targetDepth: readPositiveInteger(args, env, 'target-depth', 'WS_LOAD_TARGET_DEPTH', 8),
    clientTimeoutMs: readPositiveInteger(args, env, 'timeout-ms', 'WS_LOAD_TIMEOUT_MS', 15000),
    staggerMs: readNonNegativeInteger(args, env, 'stagger-ms', 'WS_LOAD_STAGGER_MS', 250)
  };
}

export async function runWebSocketLoadTestCli(
  argv: string[],
  env: NodeJS.ProcessEnv = process.env
): Promise<number> {
  if (argv.includes('--help') || argv.includes('-h')) {
    console.log(helpText());
    return 0;
  }

  const options = parseWebSocketLoadTestCliOptions(argv, env);
  const report = await runWebSocketLoadTest(options);
  console.log(JSON.stringify(report, null, 2));
  return report.ok ? 0 : 1;
}

function parseArgs(argv: string[]): Map<string, string> {
  const result = new Map<string, string>();
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (!arg.startsWith('--')) {
      throw new Error(`Unexpected argument: ${arg}`);
    }

    const name = arg.slice(2);
    const value = argv[index + 1];
    if (value === undefined || value.startsWith('--')) {
      throw new Error(`Missing value for --${name}`);
    }

    result.set(name, value);
    index += 1;
  }

  return result;
}

function getOption(args: Map<string, string>, name: string): string | undefined {
  return args.get(name);
}

function resolveWebSocketUrl(args: Map<string, string>, env: NodeJS.ProcessEnv): string {
  const explicitUrl = getOption(args, 'url') ?? env.WS_LOAD_URL;
  if (explicitUrl !== undefined) {
    return explicitUrl;
  }

  const baseUrl = env.SERVER_BASE_URL ?? `http://127.0.0.1:${env.PORT ?? '8787'}`;
  const url = new URL(baseUrl);
  url.protocol = url.protocol === 'https:' ? 'wss:' : 'ws:';
  if (url.pathname === '/' || url.pathname === '') {
    url.pathname = '/ws';
  }
  url.search = '';
  return url.toString();
}

function readMultiPv(args: Map<string, string>, env: NodeJS.ProcessEnv): 1 | 2 | 3 | 4 | 5 | 6 {
  const value = Number(getOption(args, 'multipv') ?? env.WS_LOAD_MULTIPV ?? 1);
  if (!Number.isInteger(value) || value < 1 || value > 6) {
    throw new Error('--multipv must be 1 through 6');
  }

  return value as 1 | 2 | 3 | 4 | 5 | 6;
}

function readPositiveInteger(
  args: Map<string, string>,
  env: NodeJS.ProcessEnv,
  argName: string,
  envName: string,
  defaultValue: number
): number {
  const value = Number(getOption(args, argName) ?? env[envName] ?? defaultValue);
  if (!Number.isInteger(value) || value <= 0) {
    throw new Error(`--${argName} must be a positive integer`);
  }

  return value;
}

function readNonNegativeInteger(
  args: Map<string, string>,
  env: NodeJS.ProcessEnv,
  argName: string,
  envName: string,
  defaultValue: number
): number {
  const value = Number(getOption(args, argName) ?? env[envName] ?? defaultValue);
  if (!Number.isInteger(value) || value < 0) {
    throw new Error(`--${argName} must be a non-negative integer`);
  }

  return value;
}

function helpText(): string {
  return [
    'Pikafish WebSocket 压测脚本',
    '',
    '用法:',
    '  npm run deploy:ws-load -- --url ws://121.37.117.12/ws --user-key pk_live_xxx',
    '',
    '常用参数:',
    '  --url            WebSocket 地址，默认由 WS_LOAD_URL 或 SERVER_BASE_URL 转换得到',
    '  --user-key       App 用户 Key，推荐用于真实线上验证',
    '  --access-key     旧版服务访问 Key，仅用于内部巡检',
    '  --clients        并发客户端数量，默认 3',
    '  --target-depth   每个客户端等到的目标深度，默认 8',
    '  --multipv        候选招数量，只能是 1 到 6，默认 1',
    '  --timeout-ms     单个客户端超时时间，默认 15000',
    '  --stagger-ms     客户端错峰启动间隔，默认 250',
    '  --fen            自定义测试局面 FEN'
  ].join('\n');
}

const currentFile = fileURLToPath(import.meta.url);
if (path.resolve(process.argv[1] ?? '') === currentFile) {
  const exitCode = await runWebSocketLoadTestCli(process.argv.slice(2));
  process.exitCode = exitCode;
}
