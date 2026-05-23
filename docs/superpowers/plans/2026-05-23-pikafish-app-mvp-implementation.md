# Pikafish Mobile Analysis App MVP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a vertical-slice Android-first Flutter app and Node.js TypeScript server that streams live Pikafish UCI analysis from a provided engine executable to the phone.

**Architecture:** Keep the Flutter app, WebSocket protocol, Node realtime gateway, analysis sessions, UCI adapter, and engine process boundary separate. Use a fake engine for automated tests first, then point the same UCI adapter at the provided Pikafish executable and NNUE file.

**Tech Stack:** Flutter/Dart, Node.js/TypeScript, WebSocket JSON, Vitest, Zod, fake UCI process tests, provided Pikafish executable, provided NNUE file, Android real-device validation.

---

## Scope And Ordering

This plan implements the approved MVP spec at `docs/superpowers/specs/2026-05-23-pikafish-app-mvp-design.md`.

The work is intentionally vertical-slice oriented:

1. Define stable protocol and server core.
2. Verify UCI parsing with tests.
3. Verify process handling with a fake engine.
4. Expose a working WebSocket server.
5. Build Flutter domain/state/UI around the same protocol.
6. Validate Android real device against the test server and provided engine package.

Do not commit real access keys, provided engine executables, NNUE files, or private server paths.

## Planned File Structure

Create or modify these paths under `D:\js\pikafish_app`:

```text
AGENTS.md
.gitignore
docs/
  superpowers/
    specs/2026-05-23-pikafish-app-mvp-design.md
    plans/2026-05-23-pikafish-app-mvp-implementation.md
  deployment/server.md
assets/
  README.md
server/
  package.json
  tsconfig.json
  vitest.config.ts
  .env.example
  src/
    index.ts
    config/env.ts
    protocol/messages.ts
    protocol/validate.ts
    gateway/websocketServer.ts
    sessions/analysisSession.ts
    sessions/sessionManager.ts
    engine/enginePool.ts
    engine/engineLease.ts
    uci/uciAdapter.ts
    uci/uciParser.ts
    uci/analysisAggregator.ts
    uci/chineseMoves.ts
    utils/logger.ts
  tests/
    fixtures/fake-pikafish.cjs
    protocol/messages.test.ts
    uci/uciParser.test.ts
    uci/analysisAggregator.test.ts
    uci/uciAdapter.fakeEngine.test.ts
    gateway/websocketServer.test.ts
apps/
  mobile/
    pubspec.yaml
    analysis_options.yaml
    lib/
      main.dart
      app/pikafish_app.dart
      core/protocol/messages.dart
      core/protocol/ws_client.dart
      core/storage/local_store.dart
      features/board/domain/piece.dart
      features/board/domain/square.dart
      features/board/domain/position_state.dart
      features/board/domain/fen_codec.dart
      features/board/domain/uci_move.dart
      features/board/domain/move_rules.dart
      features/board/domain/position_validator.dart
      features/board/presentation/board_painter.dart
      features/board/presentation/board_view.dart
      features/analysis/domain/analysis_state.dart
      features/analysis/domain/move_line.dart
      features/analysis/application/analysis_controller.dart
      features/analysis/presentation/analysis_panel.dart
      features/settings/domain/app_settings.dart
      features/settings/application/settings_controller.dart
      features/settings/presentation/settings_panel.dart
      features/positions/domain/saved_position.dart
      features/positions/application/positions_controller.dart
      features/positions/presentation/positions_panel.dart
    test/
      board/fen_codec_test.dart
      board/uci_move_test.dart
      board/move_rules_test.dart
      board/position_validator_test.dart
      protocol/messages_test.dart
      analysis/analysis_controller_test.dart
```

## Task 1: Repository Hygiene And Shared Docs

**Files:**
- Modify: `.gitignore`
- Create: `assets/README.md`
- Create: `docs/deployment/server.md`

- [ ] **Step 1: Write `.gitignore`**

Create or replace `.gitignore` with:

```gitignore
# OS/editor
.DS_Store
Thumbs.db
.idea/
.vscode/

# Secrets and local config
.env
.env.*
!.env.example
*.key
*.pem

# Provided runtime binaries and weights
assets/engine/
**/*.nnue
**/pikafish*
!docs/**/pikafish*

# Node
server/node_modules/
server/dist/
server/coverage/

# Flutter
apps/mobile/.dart_tool/
apps/mobile/.flutter-plugins
apps/mobile/.flutter-plugins-dependencies
apps/mobile/build/
apps/mobile/android/.gradle/
apps/mobile/ios/Pods/
apps/mobile/ios/Flutter/Generated.xcconfig
apps/mobile/ios/Flutter/flutter_export_environment.sh

# Superpowers visual scratch
.superpowers/brainstorm/
```

- [ ] **Step 2: Document provided UI assets**

Create `assets/README.md`:

```markdown
# Assets

Board and piece images are provided externally by the project owner.

Expected names:

- `board`
- `mask`
- `mask2`
- red pieces: `ra`, `rb`, `rc`, `rk`, `rn`, `rp`, `rr`
- black pieces: `ba`, `bb`, `bc`, `bk`, `bn`, `bp`, `br`

The Flutter app maps these asset ids to piece models. Keep replacement assets out of source control until licensing and final packaging are confirmed.

Do not store real server access keys, Pikafish executables, or NNUE files in this directory.
```

- [ ] **Step 3: Document test-server deployment contract**

Create `docs/deployment/server.md`:

```markdown
# Test Server Deployment

The MVP server uses a provided Pikafish executable and NNUE file.

Required environment variables:

```env
PORT=8787
ACCESS_KEY=replace-with-test-key
PIKAFISH_BIN=/opt/pikafish/pikafish-avx2
PIKAFISH_WORKDIR=/opt/pikafish
PIKAFISH_EVALFILE=/opt/pikafish/pikafish.nnue
ENGINE_THREADS=1
ENGINE_HASH_MB=64
ANALYSIS_UPDATE_MS=300
ANALYSIS_MAX_MS=60000
ANALYSIS_IDLE_MS=120000
```

The server talks to Pikafish through UCI. It does not compile or modify engine source.

Keep the engine package license file and source provenance with the deployed engine package because Pikafish is GPLv3.
```
```

- [ ] **Step 4: Verify docs and ignore rules**

Run:

```powershell
git status --short --untracked-files=all
rg -n "\x{FFFD}" .
```

Expected:

- `AGENTS.md`, `.gitignore`, `assets/README.md`, and `docs/deployment/server.md` appear as changed or untracked.
- `rg` finds no replacement-character matches.

- [ ] **Step 5: Commit**

```powershell
git add AGENTS.md .gitignore assets/README.md docs/deployment/server.md docs/superpowers/specs/2026-05-23-pikafish-app-mvp-design.md docs/superpowers/plans/2026-05-23-pikafish-app-mvp-implementation.md
git commit -m "docs: define pikafish app mvp plan"
```

## Task 2: Server Project Scaffold

**Files:**
- Create: `server/package.json`
- Create: `server/tsconfig.json`
- Create: `server/vitest.config.ts`
- Create: `server/.env.example`
- Create: `server/src/utils/logger.ts`

- [ ] **Step 1: Create package manifest**

Create `server/package.json`:

```json
{
  "name": "pikafish-analysis-server",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "tsx watch src/index.ts",
    "start": "node dist/index.js",
    "build": "tsc -p tsconfig.json",
    "typecheck": "tsc -p tsconfig.json --noEmit",
    "test": "vitest run --passWithNoTests",
    "test:watch": "vitest"
  },
  "dependencies": {
    "dotenv": "^16.4.7",
    "ws": "^8.18.0",
    "zod": "^3.24.1"
  },
  "devDependencies": {
    "@types/node": "^22.10.2",
    "@types/ws": "^8.5.13",
    "tsx": "^4.19.2",
    "typescript": "^5.7.2",
    "vitest": "^2.1.8"
  }
}
```

- [ ] **Step 2: Create TypeScript config**

Create `server/tsconfig.json`:

```json
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "esModuleInterop": true,
    "forceConsistentCasingInFileNames": true,
    "skipLibCheck": true,
    "outDir": "dist",
    "rootDir": "src",
    "resolveJsonModule": true
  },
  "include": ["src/**/*.ts"],
  "exclude": ["dist", "node_modules", "tests"]
}
```

- [ ] **Step 3: Create Vitest config**

Create `server/vitest.config.ts`:

```ts
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    environment: 'node',
    include: ['tests/**/*.test.ts'],
    testTimeout: 10000
  }
});
```

- [ ] **Step 4: Create example environment**

Create `server/.env.example`:

```env
PORT=8787
ACCESS_KEY=change-me
PIKAFISH_BIN=/opt/pikafish/pikafish-avx2
PIKAFISH_WORKDIR=/opt/pikafish
PIKAFISH_EVALFILE=/opt/pikafish/pikafish.nnue
ENGINE_THREADS=1
ENGINE_HASH_MB=64
ANALYSIS_UPDATE_MS=300
ANALYSIS_MAX_MS=60000
ANALYSIS_IDLE_MS=120000
```

- [ ] **Step 5: Create minimal logger**

Create `server/src/utils/logger.ts`:

```ts
export interface Logger {
  info(message: string, meta?: Record<string, unknown>): void;
  warn(message: string, meta?: Record<string, unknown>): void;
  error(message: string, meta?: Record<string, unknown>): void;
}

function write(level: 'info' | 'warn' | 'error', message: string, meta?: Record<string, unknown>) {
  const safeMeta = meta ? JSON.stringify(meta) : '';
  const line = `[${new Date().toISOString()}] ${level.toUpperCase()} ${message} ${safeMeta}`.trim();
  if (level === 'error') console.error(line);
  else console.log(line);
}

export const logger: Logger = {
  info: (message, meta) => write('info', message, meta),
  warn: (message, meta) => write('warn', message, meta),
  error: (message, meta) => write('error', message, meta)
};
```

- [ ] **Step 6: Install and verify**

Run:

```powershell
cd D:\js\pikafish_app\server
npm install
npm run typecheck
npm test
```

Expected:

- `npm install` succeeds.
- `npm run typecheck` succeeds.
- `npm test` succeeds even before test files are added.

- [ ] **Step 7: Commit**

```powershell
cd D:\js\pikafish_app
git add server/package.json server/package-lock.json server/tsconfig.json server/vitest.config.ts server/.env.example server/src/utils/logger.ts
git commit -m "chore(server): scaffold typescript service"
```

## Task 3: Server Config And Protocol Schemas

**Files:**
- Create: `server/src/config/env.ts`
- Create: `server/src/protocol/messages.ts`
- Create: `server/src/protocol/validate.ts`
- Create: `server/tests/protocol/messages.test.ts`

- [ ] **Step 1: Write protocol tests**

Create `server/tests/protocol/messages.test.ts`:

```ts
import { describe, expect, it } from 'vitest';
import { parseClientMessage } from '../../src/protocol/validate.js';

describe('parseClientMessage', () => {
  it('accepts hello messages', () => {
    const msg = parseClientMessage({
      type: 'hello',
      accessKey: 'abc',
      clientVersion: '0.1.0',
      deviceId: 'android-test'
    });
    expect(msg.type).toBe('hello');
    expect(msg.accessKey).toBe('abc');
  });

  it('accepts start_analysis with multipv 1 to 3', () => {
    const msg = parseClientMessage({
      type: 'start_analysis',
      fen: 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      multipv: 3,
      explainMode: false
    });
    expect(msg.type).toBe('start_analysis');
    expect(msg.multipv).toBe(3);
  });

  it('rejects multipv outside the MVP range', () => {
    expect(() =>
      parseClientMessage({
        type: 'start_analysis',
        fen: 'x',
        multipv: 8
      })
    ).toThrow(/Invalid client message/);
  });

  it('rejects unknown message types', () => {
    expect(() => parseClientMessage({ type: 'ping' })).toThrow(/Invalid client message/);
  });
});
```

- [ ] **Step 2: Run tests and confirm failure**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/protocol/messages.test.ts
```

Expected: FAIL because `src/protocol/validate.ts` does not exist.

- [ ] **Step 3: Define protocol types**

Create `server/src/protocol/messages.ts`:

```ts
export type ClientMessage =
  | HelloMessage
  | StartAnalysisMessage
  | UpdatePositionMessage
  | StopAnalysisMessage;

export interface HelloMessage {
  type: 'hello';
  accessKey: string;
  clientVersion: string;
  deviceId?: string;
}

export interface StartAnalysisMessage {
  type: 'start_analysis';
  fen: string;
  multipv: 1 | 2 | 3;
  explainMode?: boolean;
}

export interface UpdatePositionMessage {
  type: 'update_position';
  fen: string;
  reason: 'move' | 'edit' | 'paste' | 'reset';
}

export interface StopAnalysisMessage {
  type: 'stop_analysis';
}

export type ServerMessage =
  | AnalysisStateMessage
  | AnalysisUpdateMessage
  | AnalysisErrorMessage;

export interface AnalysisStateMessage {
  type: 'analysis_state';
  state: 'ready' | 'analyzing' | 'stopped' | 'restarting';
  fen?: string;
}

export interface AnalysisErrorMessage {
  type: 'analysis_error';
  code:
    | 'unauthorized'
    | 'invalid_message'
    | 'invalid_fen'
    | 'engine_start_failed'
    | 'engine_exited'
    | 'analysis_timeout';
  message: string;
}

export interface AnalysisUpdateMessage {
  type: 'analysis_update';
  fen: string;
  depth: number;
  elapsedMs: number;
  nodes?: number;
  nps?: number;
  lines: AnalysisLine[];
  debug?: Record<string, unknown>;
}

export interface AnalysisLine {
  multipv: 1 | 2 | 3;
  depth: number;
  scoreCp?: number;
  mate?: number;
  pv: string[];
  pvCn: string[];
  arrows: AnalysisArrow[];
  raw: string;
}

export interface AnalysisArrow {
  from: string;
  to: string;
  rank: 1 | 2 | 3;
}
```

- [ ] **Step 4: Implement runtime validation**

Create `server/src/protocol/validate.ts`:

```ts
import { z } from 'zod';
import type { ClientMessage } from './messages.js';

const helloSchema = z.object({
  type: z.literal('hello'),
  accessKey: z.string().min(1),
  clientVersion: z.string().min(1),
  deviceId: z.string().min(1).optional()
});

const startAnalysisSchema = z.object({
  type: z.literal('start_analysis'),
  fen: z.string().min(1),
  multipv: z.union([z.literal(1), z.literal(2), z.literal(3)]),
  explainMode: z.boolean().optional()
});

const updatePositionSchema = z.object({
  type: z.literal('update_position'),
  fen: z.string().min(1),
  reason: z.union([z.literal('move'), z.literal('edit'), z.literal('paste'), z.literal('reset')])
});

const stopAnalysisSchema = z.object({
  type: z.literal('stop_analysis')
});

const clientMessageSchema = z.discriminatedUnion('type', [
  helloSchema,
  startAnalysisSchema,
  updatePositionSchema,
  stopAnalysisSchema
]);

export function parseClientMessage(value: unknown): ClientMessage {
  const result = clientMessageSchema.safeParse(value);
  if (!result.success) {
    throw new Error(`Invalid client message: ${result.error.message}`);
  }
  return result.data;
}
```

- [ ] **Step 5: Implement environment config**

Create `server/src/config/env.ts`:

```ts
import 'dotenv/config';
import { z } from 'zod';

const envSchema = z.object({
  PORT: z.coerce.number().int().positive().default(8787),
  ACCESS_KEY: z.string().min(1),
  PIKAFISH_BIN: z.string().min(1),
  PIKAFISH_WORKDIR: z.string().min(1),
  PIKAFISH_EVALFILE: z.string().min(1),
  ENGINE_THREADS: z.coerce.number().int().positive().default(1),
  ENGINE_HASH_MB: z.coerce.number().int().positive().default(64),
  ANALYSIS_UPDATE_MS: z.coerce.number().int().positive().default(300),
  ANALYSIS_MAX_MS: z.coerce.number().int().positive().default(60000),
  ANALYSIS_IDLE_MS: z.coerce.number().int().positive().default(120000)
});

export type EnvConfig = z.infer<typeof envSchema>;

export function loadEnv(env: NodeJS.ProcessEnv = process.env): EnvConfig {
  const parsed = envSchema.safeParse(env);
  if (!parsed.success) {
    throw new Error(`Invalid server environment: ${parsed.error.message}`);
  }
  return parsed.data;
}
```

- [ ] **Step 6: Verify**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/protocol/messages.test.ts
npm run typecheck
```

Expected: tests pass and typecheck passes.

- [ ] **Step 7: Commit**

```powershell
cd D:\js\pikafish_app
git add server/src/config/env.ts server/src/protocol/messages.ts server/src/protocol/validate.ts server/tests/protocol/messages.test.ts
git commit -m "feat(server): define websocket protocol schemas"
```

## Task 4: UCI Parser

**Files:**
- Create: `server/src/uci/uciParser.ts`
- Create: `server/tests/uci/uciParser.test.ts`

- [ ] **Step 1: Write parser tests**

Create `server/tests/uci/uciParser.test.ts`:

```ts
import { describe, expect, it } from 'vitest';
import { parseUciInfoLine, parseBestMoveLine } from '../../src/uci/uciParser.js';

describe('parseUciInfoLine', () => {
  it('parses depth score nodes nps multipv and pv', () => {
    const parsed = parseUciInfoLine(
      'info depth 29 seldepth 38 multipv 2 score cp 78 nodes 266112000 nps 49463000 time 5400 pv h2e2 h9g7 b0c2'
    );
    expect(parsed).toEqual({
      kind: 'info',
      raw: expect.any(String),
      depth: 29,
      multipv: 2,
      scoreCp: 78,
      mate: undefined,
      nodes: 266112000,
      nps: 49463000,
      elapsedMs: 5400,
      pv: ['h2e2', 'h9g7', 'b0c2']
    });
  });

  it('parses mate scores', () => {
    const parsed = parseUciInfoLine('info depth 12 multipv 1 score mate 3 pv h2e2');
    expect(parsed?.mate).toBe(3);
    expect(parsed?.scoreCp).toBeUndefined();
  });

  it('returns null for non-info lines', () => {
    expect(parseUciInfoLine('readyok')).toBeNull();
  });
});

describe('parseBestMoveLine', () => {
  it('parses bestmove and ponder', () => {
    expect(parseBestMoveLine('bestmove h2e2 ponder h9g7')).toEqual({
      bestmove: 'h2e2',
      ponder: 'h9g7'
    });
  });
});
```

- [ ] **Step 2: Run tests and confirm failure**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/uci/uciParser.test.ts
```

Expected: FAIL because `src/uci/uciParser.ts` does not exist.

- [ ] **Step 3: Implement parser**

Create `server/src/uci/uciParser.ts`:

```ts
export interface ParsedInfoLine {
  kind: 'info';
  raw: string;
  depth?: number;
  multipv: 1 | 2 | 3;
  scoreCp?: number;
  mate?: number;
  nodes?: number;
  nps?: number;
  elapsedMs?: number;
  pv: string[];
}

export interface ParsedBestMoveLine {
  bestmove: string;
  ponder?: string;
}

function readNumber(tokens: string[], key: string): number | undefined {
  const index = tokens.indexOf(key);
  if (index < 0 || index + 1 >= tokens.length) return undefined;
  const value = Number(tokens[index + 1]);
  return Number.isFinite(value) ? value : undefined;
}

function readMultipv(tokens: string[]): 1 | 2 | 3 {
  const value = readNumber(tokens, 'multipv') ?? 1;
  if (value === 2) return 2;
  if (value === 3) return 3;
  return 1;
}

export function parseUciInfoLine(raw: string): ParsedInfoLine | null {
  const tokens = raw.trim().split(/\s+/);
  if (tokens[0] !== 'info') return null;

  const scoreIndex = tokens.indexOf('score');
  let scoreCp: number | undefined;
  let mate: number | undefined;
  if (scoreIndex >= 0 && scoreIndex + 2 < tokens.length) {
    const scoreType = tokens[scoreIndex + 1];
    const scoreValue = Number(tokens[scoreIndex + 2]);
    if (Number.isFinite(scoreValue) && scoreType === 'cp') scoreCp = scoreValue;
    if (Number.isFinite(scoreValue) && scoreType === 'mate') mate = scoreValue;
  }

  const pvIndex = tokens.indexOf('pv');
  const pv = pvIndex >= 0 ? tokens.slice(pvIndex + 1) : [];

  return {
    kind: 'info',
    raw,
    depth: readNumber(tokens, 'depth'),
    multipv: readMultipv(tokens),
    scoreCp,
    mate,
    nodes: readNumber(tokens, 'nodes'),
    nps: readNumber(tokens, 'nps'),
    elapsedMs: readNumber(tokens, 'time'),
    pv
  };
}

export function parseBestMoveLine(raw: string): ParsedBestMoveLine | null {
  const tokens = raw.trim().split(/\s+/);
  if (tokens[0] !== 'bestmove' || !tokens[1]) return null;
  const ponderIndex = tokens.indexOf('ponder');
  return {
    bestmove: tokens[1],
    ponder: ponderIndex >= 0 ? tokens[ponderIndex + 1] : undefined
  };
}
```

- [ ] **Step 4: Verify**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/uci/uciParser.test.ts
npm run typecheck
```

Expected: tests pass and typecheck passes.

- [ ] **Step 5: Commit**

```powershell
cd D:\js\pikafish_app
git add server/src/uci/uciParser.ts server/tests/uci/uciParser.test.ts
git commit -m "feat(server): parse pikafish uci info lines"
```

## Task 5: Analysis Aggregator And Chinese Move Fallback

**Files:**
- Create: `server/src/uci/chineseMoves.ts`
- Create: `server/src/uci/analysisAggregator.ts`
- Create: `server/tests/uci/analysisAggregator.test.ts`

- [ ] **Step 1: Write aggregator tests**

Create `server/tests/uci/analysisAggregator.test.ts`:

```ts
import { describe, expect, it } from 'vitest';
import { AnalysisAggregator } from '../../src/uci/analysisAggregator.js';
import type { ParsedInfoLine } from '../../src/uci/uciParser.js';

function info(overrides: Partial<ParsedInfoLine>): ParsedInfoLine {
  return {
    kind: 'info',
    raw: 'info depth 1 multipv 1 score cp 0 pv h2e2',
    multipv: 1,
    pv: ['h2e2'],
    ...overrides
  };
}

describe('AnalysisAggregator', () => {
  it('keeps the latest line per multipv', () => {
    const agg = new AnalysisAggregator('fen-a');
    agg.accept(info({ multipv: 1, depth: 10, scoreCp: 50, pv: ['h2e2'] }));
    agg.accept(info({ multipv: 1, depth: 11, scoreCp: 55, pv: ['b0c2'] }));
    const update = agg.snapshot();
    expect(update.lines).toHaveLength(1);
    expect(update.lines[0]?.depth).toBe(11);
    expect(update.lines[0]?.pv).toEqual(['b0c2']);
  });

  it('sorts lines by multipv rank and emits arrows', () => {
    const agg = new AnalysisAggregator('fen-a');
    agg.accept(info({ multipv: 2, depth: 9, scoreCp: 30, pv: ['b0c2'] }));
    agg.accept(info({ multipv: 1, depth: 10, scoreCp: 50, pv: ['h2e2'] }));
    const update = agg.snapshot();
    expect(update.lines.map((line) => line.multipv)).toEqual([1, 2]);
    expect(update.lines[0]?.arrows).toEqual([{ from: 'h2', to: 'e2', rank: 1 }]);
  });
});
```

- [ ] **Step 2: Run tests and confirm failure**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/uci/analysisAggregator.test.ts
```

Expected: FAIL because aggregator files do not exist.

- [ ] **Step 3: Implement Chinese move fallback**

Create `server/src/uci/chineseMoves.ts`:

```ts
export function uciToChineseFallback(move: string): string {
  return move;
}

export function pvToChineseFallback(pv: string[]): string[] {
  return pv.map(uciToChineseFallback);
}
```

- [ ] **Step 4: Implement aggregator**

Create `server/src/uci/analysisAggregator.ts`:

```ts
import type { AnalysisUpdateMessage, AnalysisLine } from '../protocol/messages.js';
import { pvToChineseFallback } from './chineseMoves.js';
import type { ParsedInfoLine } from './uciParser.js';

export class AnalysisAggregator {
  private readonly latest = new Map<1 | 2 | 3, ParsedInfoLine>();
  private startedAt = Date.now();

  constructor(private fen: string) {}

  reset(fen: string) {
    this.fen = fen;
    this.latest.clear();
    this.startedAt = Date.now();
  }

  accept(info: ParsedInfoLine) {
    this.latest.set(info.multipv, info);
  }

  snapshot(): AnalysisUpdateMessage {
    const parsedLines = [...this.latest.values()].sort((a, b) => a.multipv - b.multipv);
    const depth = Math.max(0, ...parsedLines.map((line) => line.depth ?? 0));
    const elapsedMs = Math.max(Date.now() - this.startedAt, ...parsedLines.map((line) => line.elapsedMs ?? 0));
    const nps = parsedLines.find((line) => line.nps !== undefined)?.nps;
    const nodes = parsedLines.find((line) => line.nodes !== undefined)?.nodes;

    return {
      type: 'analysis_update',
      fen: this.fen,
      depth,
      elapsedMs,
      nodes,
      nps,
      lines: parsedLines.map(toAnalysisLine),
      debug: { lineCount: parsedLines.length }
    };
  }
}

function toAnalysisLine(info: ParsedInfoLine): AnalysisLine {
  const firstMove = info.pv[0];
  return {
    multipv: info.multipv,
    depth: info.depth ?? 0,
    scoreCp: info.scoreCp,
    mate: info.mate,
    pv: info.pv,
    pvCn: pvToChineseFallback(info.pv),
    arrows: firstMove
      ? [{ from: firstMove.slice(0, 2), to: firstMove.slice(2, 4), rank: info.multipv }]
      : [],
    raw: info.raw
  };
}
```

- [ ] **Step 5: Verify**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/uci/analysisAggregator.test.ts
npm run typecheck
```

Expected: tests pass and typecheck passes.

- [ ] **Step 6: Commit**

```powershell
cd D:\js\pikafish_app
git add server/src/uci/chineseMoves.ts server/src/uci/analysisAggregator.ts server/tests/uci/analysisAggregator.test.ts
git commit -m "feat(server): aggregate multipv analysis updates"
```

## Task 6: Fake Engine And UCI Process Adapter

**Files:**
- Create: `server/tests/fixtures/fake-pikafish.cjs`
- Create: `server/src/engine/engineLease.ts`
- Create: `server/src/uci/uciAdapter.ts`
- Create: `server/tests/uci/uciAdapter.fakeEngine.test.ts`

- [ ] **Step 1: Create fake UCI engine**

Create `server/tests/fixtures/fake-pikafish.cjs`:

```js
const readline = require('node:readline');

const rl = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: false });

let interval = null;

function stopThinking() {
  if (interval) clearInterval(interval);
  interval = null;
}

function startThinking() {
  stopThinking();
  let depth = 1;
  interval = setInterval(() => {
    process.stdout.write(`info depth ${depth} multipv 1 score cp ${depth * 3} nodes ${depth * 1000} nps 50000 time ${depth * 100} pv h2e2 h9g7\n`);
    process.stdout.write(`info depth ${depth} multipv 2 score cp ${depth * 2} nodes ${depth * 1000} nps 50000 time ${depth * 100} pv b0c2 b9c7\n`);
    depth += 1;
  }, 50);
}

rl.on('line', (line) => {
  if (line === 'uci') process.stdout.write('id name FakePikafish\nuciok\n');
  else if (line === 'isready') process.stdout.write('readyok\n');
  else if (line.startsWith('go')) startThinking();
  else if (line === 'stop') {
    stopThinking();
    process.stdout.write('bestmove h2e2 ponder h9g7\n');
  } else if (line === 'quit') {
    stopThinking();
    process.exit(0);
  }
});
```

- [ ] **Step 2: Write adapter test**

Create `server/tests/uci/uciAdapter.fakeEngine.test.ts`:

```ts
import { afterEach, describe, expect, it } from 'vitest';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { UciAdapter } from '../../src/uci/uciAdapter.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fakeEngine = path.resolve(__dirname, '../fixtures/fake-pikafish.cjs');

let adapter: UciAdapter | undefined;

afterEach(async () => {
  await adapter?.dispose();
  adapter = undefined;
});

describe('UciAdapter with fake engine', () => {
  it('starts, receives info lines, and stops', async () => {
    const lines: string[] = [];
    adapter = new UciAdapter({
      bin: process.execPath,
      args: [fakeEngine],
      workdir: path.dirname(fakeEngine),
      evalFile: 'fake.nnue',
      threads: 1,
      hashMb: 16,
      multipv: 2,
      onLine: (line) => lines.push(line)
    });

    await adapter.start();
    await adapter.setPositionAndGo('fake fen w');
    await new Promise((resolve) => setTimeout(resolve, 140));
    await adapter.stop();

    expect(lines.some((line) => line.includes('multipv 1'))).toBe(true);
    expect(lines.some((line) => line.includes('bestmove'))).toBe(true);
  });
});
```

- [ ] **Step 3: Run test and confirm failure**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/uci/uciAdapter.fakeEngine.test.ts
```

Expected: FAIL because `src/uci/uciAdapter.ts` does not exist.

- [ ] **Step 4: Define EngineLease interface**

Create `server/src/engine/engineLease.ts`:

```ts
export interface EngineLease {
  setPositionAndGo(fen: string): Promise<void>;
  stop(): Promise<void>;
  dispose(): Promise<void>;
}
```

- [ ] **Step 5: Implement UCI process adapter**

Create `server/src/uci/uciAdapter.ts`:

```ts
import { spawn, type ChildProcessWithoutNullStreams } from 'node:child_process';
import readline from 'node:readline';
import type { EngineLease } from '../engine/engineLease.js';

export interface UciAdapterOptions {
  bin: string;
  args?: string[];
  workdir: string;
  evalFile: string;
  threads: number;
  hashMb: number;
  multipv: 1 | 2 | 3;
  explainMode?: boolean;
  onLine(line: string): void;
}

export class UciAdapter implements EngineLease {
  private child?: ChildProcessWithoutNullStreams;
  private ready = false;

  constructor(private readonly options: UciAdapterOptions) {}

  async start(): Promise<void> {
    if (this.child) return;
    this.child = spawn(this.options.bin, this.options.args ?? [], {
      cwd: this.options.workdir,
      stdio: 'pipe'
    });

    const rl = readline.createInterface({ input: this.child.stdout });
    rl.on('line', (line) => {
      if (line === 'readyok') this.ready = true;
      this.options.onLine(line);
    });

    this.child.stderr.on('data', (chunk) => {
      this.options.onLine(`stderr ${chunk.toString('utf8').trim()}`);
    });

    this.child.on('exit', (code, signal) => {
      this.options.onLine(`engine_exit code=${code ?? 'null'} signal=${signal ?? 'null'}`);
    });

    this.write('uci');
    this.write(`setoption name Threads value ${this.options.threads}`);
    this.write(`setoption name Hash value ${this.options.hashMb}`);
    this.write(`setoption name EvalFile value ${this.options.evalFile}`);
    this.write(`setoption name MultiPV value ${this.options.multipv}`);
    if (this.options.explainMode) this.write('setoption name ExplainMode value true');
    this.write('isready');

    await this.waitUntilReady();
  }

  async setPositionAndGo(fen: string): Promise<void> {
    await this.start();
    this.write(`position fen ${fen}`);
    this.write('go infinite');
  }

  async stop(): Promise<void> {
    if (!this.child) return;
    this.write('stop');
  }

  async dispose(): Promise<void> {
    if (!this.child) return;
    this.write('quit');
    this.child.kill();
    this.child = undefined;
    this.ready = false;
  }

  private write(command: string) {
    if (!this.child) throw new Error('UCI engine is not started');
    this.child.stdin.write(`${command}\n`);
  }

  private async waitUntilReady(): Promise<void> {
    const started = Date.now();
    while (!this.ready) {
      if (Date.now() - started > 5000) throw new Error('UCI engine did not become ready');
      await new Promise((resolve) => setTimeout(resolve, 20));
    }
  }
}
```

- [ ] **Step 6: Verify**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/uci/uciAdapter.fakeEngine.test.ts
npm run typecheck
```

Expected: fake engine test passes and typecheck passes.

- [ ] **Step 7: Commit**

```powershell
cd D:\js\pikafish_app
git add server/tests/fixtures/fake-pikafish.cjs server/src/engine/engineLease.ts server/src/uci/uciAdapter.ts server/tests/uci/uciAdapter.fakeEngine.test.ts
git commit -m "feat(server): run uci engine processes"
```

## Task 7: Engine Pool And Analysis Session

**Files:**
- Create: `server/src/engine/enginePool.ts`
- Create: `server/src/sessions/analysisSession.ts`
- Create: `server/src/sessions/sessionManager.ts`

- [ ] **Step 1: Implement EnginePool**

Create `server/src/engine/enginePool.ts`:

```ts
import type { EnvConfig } from '../config/env.js';
import type { EngineLease } from './engineLease.js';
import { UciAdapter } from '../uci/uciAdapter.js';

export interface LeaseRequest {
  multipv: 1 | 2 | 3;
  explainMode?: boolean;
  onLine(line: string): void;
}

export interface EnginePoolLike {
  lease(request: LeaseRequest): Promise<EngineLease>;
}

export class EnginePool implements EnginePoolLike {
  constructor(private readonly env: EnvConfig) {}

  async lease(request: LeaseRequest): Promise<EngineLease> {
    const adapter = new UciAdapter({
      bin: this.env.PIKAFISH_BIN,
      workdir: this.env.PIKAFISH_WORKDIR,
      evalFile: this.env.PIKAFISH_EVALFILE,
      threads: this.env.ENGINE_THREADS,
      hashMb: this.env.ENGINE_HASH_MB,
      multipv: request.multipv,
      explainMode: request.explainMode,
      onLine: request.onLine
    });
    await adapter.start();
    return adapter;
  }
}
```

- [ ] **Step 2: Implement AnalysisSession**

Create `server/src/sessions/analysisSession.ts`:

```ts
import type { AnalysisUpdateMessage, ServerMessage } from '../protocol/messages.js';
import type { EngineLease } from '../engine/engineLease.js';
import type { EnginePoolLike } from '../engine/enginePool.js';
import { AnalysisAggregator } from '../uci/analysisAggregator.js';
import { parseUciInfoLine } from '../uci/uciParser.js';

export interface AnalysisSessionOptions {
  enginePool: EnginePoolLike;
  updateMs: number;
  send(message: ServerMessage): void;
}

export class AnalysisSession {
  private lease?: EngineLease;
  private aggregator?: AnalysisAggregator;
  private timer?: NodeJS.Timeout;
  private currentFen?: string;
  private multipv: 1 | 2 | 3 = 1;

  constructor(private readonly options: AnalysisSessionOptions) {}

  async start(fen: string, multipv: 1 | 2 | 3, explainMode = false): Promise<void> {
    this.currentFen = fen;
    this.multipv = multipv;
    await this.stopLeaseOnly();
    this.aggregator = new AnalysisAggregator(fen);
    this.lease = await this.options.enginePool.lease({
      multipv,
      explainMode,
      onLine: (line) => this.acceptEngineLine(line)
    });
    await this.lease.setPositionAndGo(fen);
    this.startTimer();
    this.options.send({ type: 'analysis_state', state: 'analyzing', fen });
  }

  async updatePosition(fen: string): Promise<void> {
    if (!this.lease) {
      this.currentFen = fen;
      return;
    }
    await this.start(fen, this.multipv);
  }

  async stop(): Promise<void> {
    this.stopTimer();
    await this.stopLeaseOnly();
    this.options.send({ type: 'analysis_state', state: 'stopped', fen: this.currentFen });
  }

  async dispose(): Promise<void> {
    this.stopTimer();
    await this.stopLeaseOnly();
  }

  private acceptEngineLine(line: string) {
    const parsed = parseUciInfoLine(line);
    if (parsed) this.aggregator?.accept(parsed);
  }

  private startTimer() {
    this.stopTimer();
    this.timer = setInterval(() => {
      const update: AnalysisUpdateMessage | undefined = this.aggregator?.snapshot();
      if (update) this.options.send(update);
    }, this.options.updateMs);
  }

  private stopTimer() {
    if (this.timer) clearInterval(this.timer);
    this.timer = undefined;
  }

  private async stopLeaseOnly() {
    if (!this.lease) return;
    await this.lease.stop();
    await this.lease.dispose();
    this.lease = undefined;
  }
}
```

- [ ] **Step 3: Implement SessionManager**

Create `server/src/sessions/sessionManager.ts`:

```ts
import type { EnginePoolLike } from '../engine/enginePool.js';
import type { ServerMessage } from '../protocol/messages.js';
import { AnalysisSession } from './analysisSession.js';

export class SessionManager {
  constructor(
    private readonly enginePool: EnginePoolLike,
    private readonly updateMs: number
  ) {}

  create(send: (message: ServerMessage) => void): AnalysisSession {
    return new AnalysisSession({
      enginePool: this.enginePool,
      updateMs: this.updateMs,
      send
    });
  }
}
```

- [ ] **Step 4: Verify**

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
```

Expected: typecheck and all server tests pass.

- [ ] **Step 5: Commit**

```powershell
cd D:\js\pikafish_app
git add server/src/engine/enginePool.ts server/src/sessions/analysisSession.ts server/src/sessions/sessionManager.ts
git commit -m "feat(server): manage analysis sessions"
```

## Task 8: WebSocket Gateway And Server Entry

**Files:**
- Create: `server/src/gateway/websocketServer.ts`
- Create: `server/src/index.ts`
- Create: `server/tests/gateway/websocketServer.test.ts`

- [ ] **Step 1: Write gateway integration test**

Create `server/tests/gateway/websocketServer.test.ts`:

```ts
import { afterEach, describe, expect, it } from 'vitest';
import WebSocket from 'ws';
import { createServer } from 'node:http';
import { WebSocketGateway } from '../../src/gateway/websocketServer.js';
import { SessionManager } from '../../src/sessions/sessionManager.js';
import type { ServerMessage } from '../../src/protocol/messages.js';

class FakeSession {
  constructor(private readonly send: (message: ServerMessage) => void) {}
  async start(fen: string) {
    this.send({ type: 'analysis_state', state: 'analyzing', fen });
  }
  async updatePosition() {}
  async stop() {
    this.send({ type: 'analysis_state', state: 'stopped' });
  }
  async dispose() {}
}

class FakeSessionManager {
  create(send: (message: ServerMessage) => void) {
    return new FakeSession(send);
  }
}

let cleanup: (() => Promise<void>) | undefined;

afterEach(async () => {
  await cleanup?.();
  cleanup = undefined;
});

describe('WebSocketGateway', () => {
  it('rejects bad access keys and accepts valid clients', async () => {
    const httpServer = createServer();
    const gateway = new WebSocketGateway({
      accessKey: 'secret',
      sessionManager: new FakeSessionManager() as unknown as SessionManager
    });
    gateway.attach(httpServer);
    await new Promise<void>((resolve) => httpServer.listen(0, resolve));
    const address = httpServer.address();
    if (!address || typeof address === 'string') throw new Error('No test port');
    cleanup = async () => {
      await new Promise<void>((resolve) => httpServer.close(() => resolve()));
    };

    const ws = new WebSocket(`ws://127.0.0.1:${address.port}`);
    const messages: ServerMessage[] = [];
    ws.on('message', (data) => messages.push(JSON.parse(data.toString())));
    await new Promise<void>((resolve) => ws.once('open', resolve));
    ws.send(JSON.stringify({ type: 'hello', accessKey: 'secret', clientVersion: 'test' }));
    ws.send(JSON.stringify({ type: 'start_analysis', fen: 'fen w', multipv: 1 }));
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(messages.some((msg) => msg.type === 'analysis_state' && msg.state === 'analyzing')).toBe(true);
    ws.close();
  });
});
```

- [ ] **Step 2: Run test and confirm failure**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/gateway/websocketServer.test.ts
```

Expected: FAIL because gateway file does not exist.

- [ ] **Step 3: Implement WebSocket gateway**

Create `server/src/gateway/websocketServer.ts`:

```ts
import type { Server } from 'node:http';
import { WebSocketServer, type WebSocket } from 'ws';
import type { SessionManager } from '../sessions/sessionManager.js';
import { parseClientMessage } from '../protocol/validate.js';
import type { ServerMessage } from '../protocol/messages.js';

export interface WebSocketGatewayOptions {
  accessKey: string;
  sessionManager: SessionManager;
}

export class WebSocketGateway {
  constructor(private readonly options: WebSocketGatewayOptions) {}

  attach(server: Server): WebSocketServer {
    const wss = new WebSocketServer({ server });
    wss.on('connection', (socket) => this.handleConnection(socket));
    return wss;
  }

  private handleConnection(socket: WebSocket) {
    let authorized = false;
    const session = this.options.sessionManager.create((message) => send(socket, message));

    socket.on('message', async (data) => {
      try {
        const message = parseClientMessage(JSON.parse(data.toString()));
        if (message.type === 'hello') {
          if (message.accessKey !== this.options.accessKey) {
            send(socket, { type: 'analysis_error', code: 'unauthorized', message: 'Invalid access key.' });
            socket.close();
            return;
          }
          authorized = true;
          send(socket, { type: 'analysis_state', state: 'ready' });
          return;
        }

        if (!authorized) {
          send(socket, { type: 'analysis_error', code: 'unauthorized', message: 'Send hello before analysis.' });
          socket.close();
          return;
        }

        if (message.type === 'start_analysis') await session.start(message.fen, message.multipv, message.explainMode);
        if (message.type === 'update_position') await session.updatePosition(message.fen);
        if (message.type === 'stop_analysis') await session.stop();
      } catch (error) {
        send(socket, {
          type: 'analysis_error',
          code: 'invalid_message',
          message: error instanceof Error ? error.message : 'Invalid message.'
        });
      }
    });

    socket.on('close', () => {
      void session.dispose();
    });
  }
}

function send(socket: WebSocket, message: ServerMessage) {
  if (socket.readyState === socket.OPEN) socket.send(JSON.stringify(message));
}
```

- [ ] **Step 4: Implement server entry**

Create `server/src/index.ts`:

```ts
import { createServer } from 'node:http';
import { loadEnv } from './config/env.js';
import { EnginePool } from './engine/enginePool.js';
import { SessionManager } from './sessions/sessionManager.js';
import { WebSocketGateway } from './gateway/websocketServer.js';
import { logger } from './utils/logger.js';

const env = loadEnv();
const httpServer = createServer();
const enginePool = new EnginePool(env);
const sessionManager = new SessionManager(enginePool, env.ANALYSIS_UPDATE_MS);
const gateway = new WebSocketGateway({
  accessKey: env.ACCESS_KEY,
  sessionManager
});

gateway.attach(httpServer);

httpServer.listen(env.PORT, () => {
  logger.info('Pikafish analysis server listening', { port: env.PORT });
});
```

- [ ] **Step 5: Verify**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/gateway/websocketServer.test.ts
npm run typecheck
npm test
```

Expected: gateway test, typecheck, and full server tests pass.

- [ ] **Step 6: Commit**

```powershell
cd D:\js\pikafish_app
git add server/src/gateway/websocketServer.ts server/src/index.ts server/tests/gateway/websocketServer.test.ts
git commit -m "feat(server): expose analysis websocket gateway"
```

## Task 9: Flutter Project Scaffold

**Files:**
- Create/modify: `apps/mobile/pubspec.yaml`
- Create/modify: `apps/mobile/analysis_options.yaml`
- Create: `apps/mobile/lib/main.dart`
- Create: `apps/mobile/lib/app/pikafish_app.dart`

- [ ] **Step 1: Scaffold Flutter app**

Run:

```powershell
cd D:\js\pikafish_app\apps
flutter create mobile --platforms android,ios
```

Expected: Flutter creates `apps/mobile` with Android and iOS platform folders.

- [ ] **Step 2: Replace app dependencies**

Edit `apps/mobile/pubspec.yaml` so the important sections are:

```yaml
name: pikafish_mobile
description: Android-first Pikafish analysis MVP.
publish_to: "none"
version: 0.1.0+1

environment:
  sdk: ^3.6.0

dependencies:
  flutter:
    sdk: flutter
  web_socket_channel: ^3.0.1
  shared_preferences: ^2.3.4

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0

flutter:
  uses-material-design: true
  assets:
    - assets/board/
    - assets/pieces/
```

- [ ] **Step 3: Set lint config**

Create or replace `apps/mobile/analysis_options.yaml`:

```yaml
include: package:flutter_lints/flutter.yaml

linter:
  rules:
    prefer_const_constructors: true
    prefer_final_locals: true
    avoid_print: true
```

- [ ] **Step 4: Create app entry**

Create `apps/mobile/lib/main.dart`:

```dart
import 'package:flutter/material.dart';

import 'app/pikafish_app.dart';

void main() {
  runApp(const PikafishApp());
}
```

Create `apps/mobile/lib/app/pikafish_app.dart`:

```dart
import 'package:flutter/material.dart';

class PikafishApp extends StatelessWidget {
  const PikafishApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pikafish Analysis',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5A4)),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(child: Text('Pikafish Analysis MVP')),
      ),
    );
  }
}
```

- [ ] **Step 5: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter pub get
flutter analyze
flutter test
```

Expected: analyze and tests pass.

- [ ] **Step 6: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile
git commit -m "chore(mobile): scaffold flutter app"
```

## Task 10: Flutter Board Domain

**Files:**
- Create: `apps/mobile/lib/features/board/domain/piece.dart`
- Create: `apps/mobile/lib/features/board/domain/square.dart`
- Create: `apps/mobile/lib/features/board/domain/position_state.dart`
- Create: `apps/mobile/lib/features/board/domain/fen_codec.dart`
- Create: `apps/mobile/lib/features/board/domain/uci_move.dart`
- Create: `apps/mobile/test/board/fen_codec_test.dart`
- Create: `apps/mobile/test/board/uci_move_test.dart`

- [ ] **Step 1: Write FEN and UCI tests**

Create `apps/mobile/test/board/fen_codec_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';

void main() {
  test('parses and writes the starting Xiangqi FEN', () {
    const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
    final position = FenCodec.parse(fen);
    expect(position.sideToMove, SideToMove.red);
    expect(position.pieceAt(0, 0)?.code, 'br');
    expect(position.pieceAt(4, 9)?.code, 'rk');
    expect(FenCodec.write(position), fen);
  });
}
```

Create `apps/mobile/test/board/uci_move_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/uci_move.dart';

void main() {
  test('converts UCI move to board squares', () {
    final move = UciMove.parse('h2e2');
    expect(move.from.file, 7);
    expect(move.from.rank, 2);
    expect(move.to.file, 4);
    expect(move.to.rank, 2);
  });
}
```

- [ ] **Step 2: Run tests and confirm failure**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/board/fen_codec_test.dart test/board/uci_move_test.dart
```

Expected: FAIL because board domain files do not exist.

- [ ] **Step 3: Implement board domain files**

Create `apps/mobile/lib/features/board/domain/piece.dart`:

```dart
enum PieceColor { red, black }

enum PieceRole { king, advisor, bishop, knight, rook, cannon, pawn }

class Piece {
  const Piece({required this.color, required this.role});

  final PieceColor color;
  final PieceRole role;

  String get code {
    final prefix = color == PieceColor.red ? 'r' : 'b';
    final suffix = switch (role) {
      PieceRole.king => 'k',
      PieceRole.advisor => 'a',
      PieceRole.bishop => 'b',
      PieceRole.knight => 'n',
      PieceRole.rook => 'r',
      PieceRole.cannon => 'c',
      PieceRole.pawn => 'p',
    };
    return '$prefix$suffix';
  }
}
```

Create `apps/mobile/lib/features/board/domain/square.dart`:

```dart
class BoardSquare {
  const BoardSquare(this.file, this.rank);

  final int file;
  final int rank;

  bool get isInsideBoard => file >= 0 && file < 9 && rank >= 0 && rank < 10;
}
```

Create `apps/mobile/lib/features/board/domain/position_state.dart`:

```dart
import 'piece.dart';

enum SideToMove { red, black }

enum BoardMode { play, edit }

class PositionState {
  PositionState({
    required this.board,
    required this.sideToMove,
    this.mode = BoardMode.play,
  });

  final List<List<Piece?>> board;
  final SideToMove sideToMove;
  final BoardMode mode;

  Piece? pieceAt(int file, int rank) => board[rank][file];

  PositionState copyWith({
    List<List<Piece?>>? board,
    SideToMove? sideToMove,
    BoardMode? mode,
  }) {
    return PositionState(
      board: board ?? this.board,
      sideToMove: sideToMove ?? this.sideToMove,
      mode: mode ?? this.mode,
    );
  }
}
```

Create `apps/mobile/lib/features/board/domain/uci_move.dart`:

```dart
import 'square.dart';

class UciMove {
  const UciMove({required this.from, required this.to});

  final BoardSquare from;
  final BoardSquare to;

  static UciMove parse(String value) {
    if (value.length != 4) throw FormatException('Invalid UCI move: $value');
    return UciMove(
      from: BoardSquare(_file(value.codeUnitAt(0)), _rank(value.codeUnitAt(1))),
      to: BoardSquare(_file(value.codeUnitAt(2)), _rank(value.codeUnitAt(3))),
    );
  }

  static int _file(int codeUnit) => codeUnit - 'a'.codeUnitAt(0);
  static int _rank(int codeUnit) => codeUnit - '0'.codeUnitAt(0);
}
```

Create `apps/mobile/lib/features/board/domain/fen_codec.dart`:

```dart
import 'piece.dart';
import 'position_state.dart';

class FenCodec {
  static PositionState parse(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) throw FormatException('Invalid FEN: $fen');
    final ranks = parts[0].split('/');
    if (ranks.length != 10) throw FormatException('Invalid rank count: $fen');

    final board = List.generate(10, (_) => List<Piece?>.filled(9, null));
    for (var rank = 0; rank < 10; rank += 1) {
      var file = 0;
      for (final char in ranks[rank].split('')) {
        final empty = int.tryParse(char);
        if (empty != null) {
          file += empty;
        } else {
          board[rank][file] = _pieceFromFen(char);
          file += 1;
        }
      }
      if (file != 9) throw FormatException('Invalid file count in rank $rank: $fen');
    }

    return PositionState(
      board: board,
      sideToMove: parts[1] == 'w' ? SideToMove.red : SideToMove.black,
    );
  }

  static String write(PositionState position) {
    final rows = <String>[];
    for (var rank = 0; rank < 10; rank += 1) {
      final buffer = StringBuffer();
      var empty = 0;
      for (var file = 0; file < 9; file += 1) {
        final piece = position.board[rank][file];
        if (piece == null) {
          empty += 1;
          continue;
        }
        if (empty > 0) {
          buffer.write(empty);
          empty = 0;
        }
        buffer.write(_pieceToFen(piece));
      }
      if (empty > 0) buffer.write(empty);
      rows.add(buffer.toString());
    }
    return '${rows.join('/')} ${position.sideToMove == SideToMove.red ? 'w' : 'b'}';
  }

  static Piece _pieceFromFen(String char) {
    final color = char.toUpperCase() == char ? PieceColor.red : PieceColor.black;
    final role = switch (char.toLowerCase()) {
      'k' => PieceRole.king,
      'a' => PieceRole.advisor,
      'b' => PieceRole.bishop,
      'n' => PieceRole.knight,
      'r' => PieceRole.rook,
      'c' => PieceRole.cannon,
      'p' => PieceRole.pawn,
      _ => throw FormatException('Invalid piece: $char'),
    };
    return Piece(color: color, role: role);
  }

  static String _pieceToFen(Piece piece) {
    final lower = switch (piece.role) {
      PieceRole.king => 'k',
      PieceRole.advisor => 'a',
      PieceRole.bishop => 'b',
      PieceRole.knight => 'n',
      PieceRole.rook => 'r',
      PieceRole.cannon => 'c',
      PieceRole.pawn => 'p',
    };
    return piece.color == PieceColor.red ? lower.toUpperCase() : lower;
  }
}
```

- [ ] **Step 4: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/board/fen_codec_test.dart test/board/uci_move_test.dart
flutter analyze
```

Expected: tests pass and analyze passes.

- [ ] **Step 5: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/features/board/domain apps/mobile/test/board
git commit -m "feat(mobile): add board fen and uci domain"
```

## Task 11: Position Validation And Basic Move Rules

**Files:**
- Create: `apps/mobile/lib/features/board/domain/position_validator.dart`
- Create: `apps/mobile/lib/features/board/domain/move_rules.dart`
- Create: `apps/mobile/test/board/position_validator_test.dart`
- Create: `apps/mobile/test/board/move_rules_test.dart`

- [ ] **Step 1: Write validation and move-rule tests**

Create `apps/mobile/test/board/position_validator_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/position_validator.dart';

void main() {
  test('accepts the starting position', () {
    final position = FenCodec.parse('rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w');
    expect(PositionValidator.validate(position).isValid, isTrue);
  });

  test('rejects missing kings', () {
    final position = FenCodec.parse('9/9/9/9/9/9/9/9/9/9 w');
    final result = PositionValidator.validate(position);
    expect(result.isValid, isFalse);
    expect(result.errors, contains('red_king_count'));
    expect(result.errors, contains('black_king_count'));
  });

  test('rejects facing kings', () {
    final position = FenCodec.parse('4k4/9/9/9/9/9/9/9/9/4K4 w');
    final result = PositionValidator.validate(position);
    expect(result.isValid, isFalse);
    expect(result.errors, contains('facing_kings'));
  });
}
```

Create `apps/mobile/test/board/move_rules_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/move_rules.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';

void main() {
  test('rook moves along clear ranks and files', () {
    final position = FenCodec.parse('4k4/9/9/9/9/9/9/9/9/R3K4 w');
    expect(MoveRules.isLegalMove(position, const BoardSquare(0, 9), const BoardSquare(0, 0)), isTrue);
    expect(MoveRules.isLegalMove(position, const BoardSquare(0, 9), const BoardSquare(1, 8)), isFalse);
  });

  test('cannon capture requires exactly one screen', () {
    final position = FenCodec.parse('4k4/9/9/9/9/9/9/4P4/9/4C4 w');
    expect(MoveRules.isLegalMove(position, const BoardSquare(4, 9), const BoardSquare(4, 0)), isTrue);
  });

  test('knight leg can be blocked', () {
    final position = FenCodec.parse('4k4/9/9/9/9/9/9/9/4P4/3NK4 w');
    expect(MoveRules.isLegalMove(position, const BoardSquare(3, 9), const BoardSquare(4, 7)), isFalse);
  });
}
```

- [ ] **Step 2: Run tests and confirm failure**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/board/position_validator_test.dart test/board/move_rules_test.dart
```

Expected: FAIL because validator and move-rule files do not exist.

- [ ] **Step 3: Implement validator and move rules**

Create `apps/mobile/lib/features/board/domain/position_validator.dart`:

```dart
import 'piece.dart';
import 'position_state.dart';

class PositionValidationResult {
  const PositionValidationResult(this.errors);

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}

class PositionValidator {
  static PositionValidationResult validate(PositionState position) {
    final errors = <String>[];
    final redKings = _count(position, PieceColor.red, PieceRole.king);
    final blackKings = _count(position, PieceColor.black, PieceRole.king);
    if (redKings != 1) errors.add('red_king_count');
    if (blackKings != 1) errors.add('black_king_count');
    if (_kingsFace(position)) errors.add('facing_kings');
    return PositionValidationResult(errors);
  }

  static int _count(PositionState position, PieceColor color, PieceRole role) {
    var total = 0;
    for (final row in position.board) {
      for (final piece in row) {
        if (piece?.color == color && piece?.role == role) total += 1;
      }
    }
    return total;
  }

  static bool _kingsFace(PositionState position) {
    int? redFile;
    int? redRank;
    int? blackFile;
    int? blackRank;
    for (var rank = 0; rank < 10; rank += 1) {
      for (var file = 0; file < 9; file += 1) {
        final piece = position.pieceAt(file, rank);
        if (piece?.role != PieceRole.king) continue;
        if (piece!.color == PieceColor.red) {
          redFile = file;
          redRank = rank;
        } else {
          blackFile = file;
          blackRank = rank;
        }
      }
    }
    if (redFile == null || blackFile == null || redFile != blackFile) return false;
    final minRank = redRank! < blackRank! ? redRank : blackRank;
    final maxRank = redRank > blackRank ? redRank : blackRank;
    for (var rank = minRank! + 1; rank < maxRank!; rank += 1) {
      if (position.pieceAt(redFile!, rank) != null) return false;
    }
    return true;
  }
}
```

Create `apps/mobile/lib/features/board/domain/move_rules.dart`:

```dart
import 'piece.dart';
import 'position_state.dart';
import 'square.dart';

class MoveRules {
  static bool isLegalMove(PositionState position, BoardSquare from, BoardSquare to) {
    if (!from.isInsideBoard || !to.isInsideBoard) return false;
    final piece = position.pieceAt(from.file, from.rank);
    if (piece == null) return false;
    final target = position.pieceAt(to.file, to.rank);
    if (target?.color == piece.color) return false;

    return switch (piece.role) {
      PieceRole.rook => _isStraightClear(position, from, to),
      PieceRole.cannon => _isLegalCannon(position, from, to, target != null),
      PieceRole.knight => _isLegalKnight(position, from, to),
      PieceRole.king => _isLegalKing(from, to, piece.color),
      PieceRole.advisor => _isLegalAdvisor(from, to, piece.color),
      PieceRole.bishop => _isLegalBishop(position, from, to, piece.color),
      PieceRole.pawn => _isLegalPawn(from, to, piece.color),
    };
  }

  static bool _isStraightClear(PositionState position, BoardSquare from, BoardSquare to) {
    if (from.file != to.file && from.rank != to.rank) return false;
    return _screenCount(position, from, to) == 0;
  }

  static bool _isLegalCannon(PositionState position, BoardSquare from, BoardSquare to, bool capture) {
    if (from.file != to.file && from.rank != to.rank) return false;
    final screens = _screenCount(position, from, to);
    return capture ? screens == 1 : screens == 0;
  }

  static int _screenCount(PositionState position, BoardSquare from, BoardSquare to) {
    final fileStep = to.file.compareTo(from.file);
    final rankStep = to.rank.compareTo(from.rank);
    var file = from.file + fileStep;
    var rank = from.rank + rankStep;
    var screens = 0;
    while (file != to.file || rank != to.rank) {
      if (position.pieceAt(file, rank) != null) screens += 1;
      file += fileStep;
      rank += rankStep;
    }
    return screens;
  }

  static bool _isLegalKnight(PositionState position, BoardSquare from, BoardSquare to) {
    final df = to.file - from.file;
    final dr = to.rank - from.rank;
    if (!((df.abs() == 1 && dr.abs() == 2) || (df.abs() == 2 && dr.abs() == 1))) return false;
    final leg = df.abs() == 2
        ? BoardSquare(from.file + df.sign, from.rank)
        : BoardSquare(from.file, from.rank + dr.sign);
    return position.pieceAt(leg.file, leg.rank) == null;
  }

  static bool _isLegalKing(BoardSquare from, BoardSquare to, PieceColor color) {
    final inPalace = to.file >= 3 && to.file <= 5 && (color == PieceColor.red ? to.rank >= 7 : to.rank <= 2);
    final oneStep = (to.file - from.file).abs() + (to.rank - from.rank).abs() == 1;
    return inPalace && oneStep;
  }

  static bool _isLegalAdvisor(BoardSquare from, BoardSquare to, PieceColor color) {
    final inPalace = to.file >= 3 && to.file <= 5 && (color == PieceColor.red ? to.rank >= 7 : to.rank <= 2);
    return inPalace && (to.file - from.file).abs() == 1 && (to.rank - from.rank).abs() == 1;
  }

  static bool _isLegalBishop(PositionState position, BoardSquare from, BoardSquare to, PieceColor color) {
    if ((to.file - from.file).abs() != 2 || (to.rank - from.rank).abs() != 2) return false;
    if (color == PieceColor.red && to.rank < 5) return false;
    if (color == PieceColor.black && to.rank > 4) return false;
    final eye = BoardSquare((from.file + to.file) ~/ 2, (from.rank + to.rank) ~/ 2);
    return position.pieceAt(eye.file, eye.rank) == null;
  }

  static bool _isLegalPawn(BoardSquare from, BoardSquare to, PieceColor color) {
    final df = to.file - from.file;
    final dr = to.rank - from.rank;
    final forward = color == PieceColor.red ? -1 : 1;
    if (df == 0 && dr == forward) return true;
    final crossedRiver = color == PieceColor.red ? from.rank <= 4 : from.rank >= 5;
    return crossedRiver && dr == 0 && df.abs() == 1;
  }
}
```

- [ ] **Step 4: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/board/position_validator_test.dart test/board/move_rules_test.dart
flutter analyze
```

Expected: tests pass and analyze passes.

- [ ] **Step 5: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/features/board/domain/position_validator.dart apps/mobile/lib/features/board/domain/move_rules.dart apps/mobile/test/board/position_validator_test.dart apps/mobile/test/board/move_rules_test.dart
git commit -m "feat(mobile): validate positions and legal moves"
```

## Task 12: Flutter Protocol And WebSocket Client

**Files:**
- Create: `apps/mobile/lib/core/protocol/messages.dart`
- Create: `apps/mobile/lib/core/protocol/ws_client.dart`
- Create: `apps/mobile/test/protocol/messages_test.dart`

- [ ] **Step 1: Write protocol tests**

Create `apps/mobile/test/protocol/messages_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';

void main() {
  test('decodes analysis_update', () {
    final message = ServerMessage.fromJson({
      'type': 'analysis_update',
      'fen': 'fen w',
      'depth': 29,
      'elapsedMs': 6100,
      'nps': 49686000,
      'lines': [
        {
          'multipv': 1,
          'depth': 29,
          'scoreCp': 89,
          'pv': ['h2e2'],
          'pvCn': ['炮二平五'],
          'arrows': [
            {'from': 'h2', 'to': 'e2', 'rank': 1}
          ],
          'raw': 'info depth 29 multipv 1'
        }
      ]
    });

    expect(message, isA<AnalysisUpdate>());
    final update = message as AnalysisUpdate;
    expect(update.lines.first.pvCn.first, '炮二平五');
  });
}
```

- [ ] **Step 2: Run test and confirm failure**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/protocol/messages_test.dart
```

Expected: FAIL because protocol files do not exist.

- [ ] **Step 3: Implement protocol messages**

Create `apps/mobile/lib/core/protocol/messages.dart`:

```dart
sealed class ServerMessage {
  const ServerMessage();

  factory ServerMessage.fromJson(Map<String, dynamic> json) {
    return switch (json['type']) {
      'analysis_update' => AnalysisUpdate.fromJson(json),
      'analysis_state' => AnalysisStateMessage(json['state'] as String, json['fen'] as String?),
      'analysis_error' => AnalysisError(json['code'] as String, json['message'] as String),
      _ => throw FormatException('Unknown server message: ${json['type']}'),
    };
  }
}

class AnalysisStateMessage extends ServerMessage {
  const AnalysisStateMessage(this.state, this.fen);

  final String state;
  final String? fen;
}

class AnalysisError extends ServerMessage {
  const AnalysisError(this.code, this.message);

  final String code;
  final String message;
}

class AnalysisUpdate extends ServerMessage {
  const AnalysisUpdate({
    required this.fen,
    required this.depth,
    required this.elapsedMs,
    required this.lines,
    this.nodes,
    this.nps,
  });

  final String fen;
  final int depth;
  final int elapsedMs;
  final int? nodes;
  final int? nps;
  final List<AnalysisLineDto> lines;

  factory AnalysisUpdate.fromJson(Map<String, dynamic> json) {
    return AnalysisUpdate(
      fen: json['fen'] as String,
      depth: json['depth'] as int,
      elapsedMs: json['elapsedMs'] as int,
      nodes: json['nodes'] as int?,
      nps: json['nps'] as int?,
      lines: (json['lines'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(AnalysisLineDto.fromJson)
          .toList(),
    );
  }
}

class AnalysisLineDto {
  const AnalysisLineDto({
    required this.multipv,
    required this.depth,
    required this.pv,
    required this.pvCn,
    required this.arrows,
    required this.raw,
    this.scoreCp,
    this.mate,
  });

  final int multipv;
  final int depth;
  final int? scoreCp;
  final int? mate;
  final List<String> pv;
  final List<String> pvCn;
  final List<AnalysisArrowDto> arrows;
  final String raw;

  factory AnalysisLineDto.fromJson(Map<String, dynamic> json) {
    return AnalysisLineDto(
      multipv: json['multipv'] as int,
      depth: json['depth'] as int,
      scoreCp: json['scoreCp'] as int?,
      mate: json['mate'] as int?,
      pv: (json['pv'] as List<dynamic>).cast<String>(),
      pvCn: (json['pvCn'] as List<dynamic>).cast<String>(),
      arrows: (json['arrows'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(AnalysisArrowDto.fromJson)
          .toList(),
      raw: json['raw'] as String,
    );
  }
}

class AnalysisArrowDto {
  const AnalysisArrowDto({required this.from, required this.to, required this.rank});

  final String from;
  final String to;
  final int rank;

  factory AnalysisArrowDto.fromJson(Map<String, dynamic> json) {
    return AnalysisArrowDto(
      from: json['from'] as String,
      to: json['to'] as String,
      rank: json['rank'] as int,
    );
  }
}
```

- [ ] **Step 4: Implement WebSocket client**

Create `apps/mobile/lib/core/protocol/ws_client.dart`:

```dart
import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'messages.dart';

class AnalysisWsClient {
  AnalysisWsClient();

  WebSocketChannel? _channel;
  final _messages = StreamController<ServerMessage>.broadcast();

  Stream<ServerMessage> get messages => _messages.stream;

  void connect(Uri uri, {required String accessKey, required String clientVersion}) {
    _channel = WebSocketChannel.connect(uri);
    _channel!.stream.listen((event) {
      final json = jsonDecode(event as String) as Map<String, dynamic>;
      _messages.add(ServerMessage.fromJson(json));
    }, onError: _messages.addError);
    send({
      'type': 'hello',
      'accessKey': accessKey,
      'clientVersion': clientVersion,
    });
  }

  void startAnalysis({required String fen, required int multipv}) {
    send({'type': 'start_analysis', 'fen': fen, 'multipv': multipv});
  }

  void updatePosition({required String fen, required String reason}) {
    send({'type': 'update_position', 'fen': fen, 'reason': reason});
  }

  void stopAnalysis() {
    send({'type': 'stop_analysis'});
  }

  void send(Map<String, dynamic> message) {
    _channel?.sink.add(jsonEncode(message));
  }

  Future<void> close() async {
    await _channel?.sink.close();
    await _messages.close();
  }
}
```

- [ ] **Step 5: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/protocol/messages_test.dart
flutter analyze
```

Expected: protocol test and analyze pass.

- [ ] **Step 6: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/core/protocol apps/mobile/test/protocol
git commit -m "feat(mobile): add analysis websocket protocol"
```

## Task 13: Analysis State And Controller

**Files:**
- Create: `apps/mobile/lib/features/analysis/domain/move_line.dart`
- Create: `apps/mobile/lib/features/analysis/domain/analysis_state.dart`
- Create: `apps/mobile/lib/features/analysis/application/analysis_controller.dart`
- Create: `apps/mobile/test/analysis/analysis_controller_test.dart`

- [ ] **Step 1: Write controller test**

Create `apps/mobile/test/analysis/analysis_controller_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/application/analysis_controller.dart';

void main() {
  test('tracks enabled state and requested multipv', () {
    final controller = AnalysisController();
    expect(controller.state.enabled, isFalse);
    controller.setMultipv(3);
    controller.enable('fen w');
    expect(controller.state.enabled, isTrue);
    expect(controller.state.multipv, 3);
    expect(controller.state.currentFen, 'fen w');
    controller.disable();
    expect(controller.state.enabled, isFalse);
  });
}
```

- [ ] **Step 2: Run test and confirm failure**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/analysis/analysis_controller_test.dart
```

Expected: FAIL because analysis files do not exist.

- [ ] **Step 3: Implement analysis models**

Create `apps/mobile/lib/features/analysis/domain/move_line.dart`:

```dart
class MoveLine {
  const MoveLine({
    required this.multipv,
    required this.depth,
    required this.pv,
    required this.pvCn,
    required this.raw,
    this.scoreCp,
    this.mate,
  });

  final int multipv;
  final int depth;
  final int? scoreCp;
  final int? mate;
  final List<String> pv;
  final List<String> pvCn;
  final String raw;
}
```

Create `apps/mobile/lib/features/analysis/domain/analysis_state.dart`:

```dart
import 'move_line.dart';

enum AnalysisConnectionState { disconnected, connecting, ready, analyzing, error }

class AnalysisState {
  const AnalysisState({
    this.enabled = false,
    this.connection = AnalysisConnectionState.disconnected,
    this.multipv = 3,
    this.currentFen,
    this.depth = 0,
    this.elapsedMs = 0,
    this.nps,
    this.nodes,
    this.lines = const [],
    this.errorText,
  });

  final bool enabled;
  final AnalysisConnectionState connection;
  final int multipv;
  final String? currentFen;
  final int depth;
  final int elapsedMs;
  final int? nps;
  final int? nodes;
  final List<MoveLine> lines;
  final String? errorText;

  AnalysisState copyWith({
    bool? enabled,
    AnalysisConnectionState? connection,
    int? multipv,
    String? currentFen,
    int? depth,
    int? elapsedMs,
    int? nps,
    int? nodes,
    List<MoveLine>? lines,
    String? errorText,
  }) {
    return AnalysisState(
      enabled: enabled ?? this.enabled,
      connection: connection ?? this.connection,
      multipv: multipv ?? this.multipv,
      currentFen: currentFen ?? this.currentFen,
      depth: depth ?? this.depth,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      nps: nps ?? this.nps,
      nodes: nodes ?? this.nodes,
      lines: lines ?? this.lines,
      errorText: errorText ?? this.errorText,
    );
  }
}
```

- [ ] **Step 4: Implement controller**

Create `apps/mobile/lib/features/analysis/application/analysis_controller.dart`:

```dart
import 'package:flutter/foundation.dart';

import '../domain/analysis_state.dart';

class AnalysisController extends ChangeNotifier {
  AnalysisState _state = const AnalysisState();

  AnalysisState get state => _state;

  void setMultipv(int value) {
    if (value < 1 || value > 3) throw RangeError.range(value, 1, 3, 'multipv');
    _state = _state.copyWith(multipv: value);
    notifyListeners();
  }

  void enable(String fen) {
    _state = _state.copyWith(
      enabled: true,
      currentFen: fen,
      connection: AnalysisConnectionState.analyzing,
    );
    notifyListeners();
  }

  void disable() {
    _state = _state.copyWith(
      enabled: false,
      connection: AnalysisConnectionState.ready,
    );
    notifyListeners();
  }
}
```

- [ ] **Step 5: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/analysis/analysis_controller_test.dart
flutter analyze
```

Expected: controller test and analyze pass.

- [ ] **Step 6: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/features/analysis apps/mobile/test/analysis
git commit -m "feat(mobile): add analysis state controller"
```

## Task 14: Board Rendering With Replaceable Assets

**Files:**
- Create: `apps/mobile/lib/features/board/presentation/board_painter.dart`
- Create: `apps/mobile/lib/features/board/presentation/board_view.dart`

- [ ] **Step 1: Implement board painter**

Create `apps/mobile/lib/features/board/presentation/board_painter.dart`:

```dart
import 'package:flutter/material.dart';

class BoardPainter extends CustomPainter {
  const BoardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1F2937)
      ..strokeWidth = 1;
    final cellW = size.width / 8;
    final cellH = size.height / 9;

    for (var file = 0; file < 9; file += 1) {
      final x = file * cellW;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var rank = 0; rank < 10; rank += 1) {
      final y = rank * cellH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    canvas.drawLine(Offset(3 * cellW, 0), Offset(5 * cellW, 2 * cellH), paint);
    canvas.drawLine(Offset(5 * cellW, 0), Offset(3 * cellW, 2 * cellH), paint);
    canvas.drawLine(Offset(3 * cellW, 7 * cellH), Offset(5 * cellW, 9 * cellH), paint);
    canvas.drawLine(Offset(5 * cellW, 7 * cellH), Offset(3 * cellW, 9 * cellH), paint);
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => false;
}
```

- [ ] **Step 2: Implement board view**

Create `apps/mobile/lib/features/board/presentation/board_view.dart`:

```dart
import 'package:flutter/material.dart';

import '../domain/piece.dart';
import '../domain/position_state.dart';
import 'board_painter.dart';

class BoardView extends StatelessWidget {
  const BoardView({super.key, required this.position});

  final PositionState position;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 9 / 10,
      child: Container(
        color: const Color(0xFFCFE5D7),
        padding: const EdgeInsets.all(18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cellW = constraints.maxWidth / 8;
            final cellH = constraints.maxHeight / 9;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned.fill(child: CustomPaint(painter: BoardPainter())),
                for (var rank = 0; rank < 10; rank += 1)
                  for (var file = 0; file < 9; file += 1)
                    if (position.pieceAt(file, rank) != null)
                      Positioned(
                        left: file * cellW - 16,
                        top: rank * cellH - 16,
                        width: 32,
                        height: 32,
                        child: _PieceDisc(piece: position.pieceAt(file, rank)!),
                      ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PieceDisc extends StatelessWidget {
  const _PieceDisc({required this.piece});

  final Piece piece;

  @override
  Widget build(BuildContext context) {
    final isRed = piece.color == PieceColor.red;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isRed ? const Color(0xFFB91C1C) : const Color(0xFF111827),
      ),
      child: Center(
        child: Text(
          _label(piece),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  String _label(Piece piece) {
    return switch (piece.role) {
      PieceRole.king => piece.color == PieceColor.red ? '帅' : '将',
      PieceRole.advisor => piece.color == PieceColor.red ? '仕' : '士',
      PieceRole.bishop => piece.color == PieceColor.red ? '相' : '象',
      PieceRole.knight => '马',
      PieceRole.rook => '车',
      PieceRole.cannon => '炮',
      PieceRole.pawn => piece.color == PieceColor.red ? '兵' : '卒',
    };
  }
}
```

- [ ] **Step 3: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter analyze
flutter test
```

Expected: analyze and tests pass.

- [ ] **Step 4: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/features/board/presentation
git commit -m "feat(mobile): render xiangqi board prototype"
```

## Task 15: Analysis Screen Vertical Slice UI

**Files:**
- Modify: `apps/mobile/lib/app/pikafish_app.dart`
- Create: `apps/mobile/lib/features/analysis/presentation/analysis_panel.dart`

- [ ] **Step 1: Create analysis panel**

Create `apps/mobile/lib/features/analysis/presentation/analysis_panel.dart`:

```dart
import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';

class AnalysisPanel extends StatelessWidget {
  const AnalysisPanel({super.key, required this.state});

  final AnalysisState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: Colors.white,
          child: Row(
            children: [
              Text('深${state.depth}'),
              const SizedBox(width: 12),
              Text('${state.elapsedMs / 1000}s'),
              const SizedBox(width: 12),
              Expanded(child: Text(state.nps == null ? 'nps --' : 'nps ${state.nps}')),
              Text('${state.multipv}线'),
            ],
          ),
        ),
        for (final line in state.lines)
          ListTile(
            dense: true,
            title: Text(line.pvCn.isEmpty ? line.pv.join(' ') : line.pvCn.join('  ')),
            leading: Text(line.scoreCp == null ? 'M${line.mate}' : '${line.scoreCp}'),
            subtitle: Text('深${line.depth}  ${line.raw}'),
          ),
      ],
    );
  }
}
```

- [ ] **Step 2: Wire prototype home screen**

Modify `apps/mobile/lib/app/pikafish_app.dart` to:

```dart
import 'package:flutter/material.dart';

import '../features/analysis/domain/analysis_state.dart';
import '../features/analysis/presentation/analysis_panel.dart';
import '../features/board/domain/fen_codec.dart';
import '../features/board/presentation/board_view.dart';

class PikafishApp extends StatelessWidget {
  const PikafishApp({super.key});

  static const startFen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  @override
  Widget build(BuildContext context) {
    final position = FenCodec.parse(startFen);
    return MaterialApp(
      title: 'Pikafish Analysis',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0EA5A4)),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Pikafish'),
          actions: const [
            Icon(Icons.add),
            SizedBox(width: 12),
            Icon(Icons.settings),
            SizedBox(width: 12),
          ],
        ),
        body: Column(
          children: [
            BoardView(position: position),
            const Expanded(
              child: SingleChildScrollView(
                child: AnalysisPanel(state: AnalysisState()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: Verify UI locally**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter analyze
flutter test
flutter run -d android
```

Expected:

- analyze and tests pass.
- Android device shows the prototype board and analysis panel.

- [ ] **Step 4: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/app/pikafish_app.dart apps/mobile/lib/features/analysis/presentation/analysis_panel.dart
git commit -m "feat(mobile): add analysis screen prototype"
```

## Task 16: Local Settings And Saved Positions

**Files:**
- Create: `apps/mobile/lib/features/settings/domain/app_settings.dart`
- Create: `apps/mobile/lib/core/storage/local_store.dart`
- Create: `apps/mobile/lib/features/settings/application/settings_controller.dart`
- Create: `apps/mobile/lib/features/positions/domain/saved_position.dart`
- Create: `apps/mobile/lib/features/positions/application/positions_controller.dart`

- [ ] **Step 1: Implement settings model**

Create `apps/mobile/lib/features/settings/domain/app_settings.dart`:

```dart
class AppSettings {
  const AppSettings({
    required this.serverUrl,
    required this.accessKey,
    this.multipv = 3,
  });

  final String serverUrl;
  final String accessKey;
  final int multipv;

  Map<String, Object?> toJson() => {
        'serverUrl': serverUrl,
        'accessKey': accessKey,
        'multipv': multipv,
      };

  factory AppSettings.fromJson(Map<String, Object?> json) {
    return AppSettings(
      serverUrl: json['serverUrl'] as String? ?? 'ws://localhost:8787',
      accessKey: json['accessKey'] as String? ?? '',
      multipv: json['multipv'] as int? ?? 3,
    );
  }
}
```

- [ ] **Step 2: Implement local store**

Create `apps/mobile/lib/core/storage/local_store.dart`:

```dart
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalStore {
  static const _settingsKey = 'settings';
  static const _positionsKey = 'positions';

  Future<Map<String, Object?>> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map<String, dynamic>).cast<String, Object?>();
  }

  Future<void> saveSettings(Map<String, Object?> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(value));
  }

  Future<List<String>> loadPositions() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_positionsKey) ?? const [];
  }

  Future<void> savePositions(List<String> positions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_positionsKey, positions);
  }
}
```

- [ ] **Step 3: Implement controllers**

Create `apps/mobile/lib/features/settings/application/settings_controller.dart`:

```dart
import 'package:flutter/foundation.dart';

import '../../../core/storage/local_store.dart';
import '../domain/app_settings.dart';

class SettingsController extends ChangeNotifier {
  SettingsController(this._store);

  final LocalStore _store;
  AppSettings _settings = const AppSettings(serverUrl: 'ws://localhost:8787', accessKey: '');

  AppSettings get settings => _settings;

  Future<void> load() async {
    _settings = AppSettings.fromJson(await _store.loadSettings());
    notifyListeners();
  }

  Future<void> save(AppSettings settings) async {
    _settings = settings;
    await _store.saveSettings(settings.toJson());
    notifyListeners();
  }
}
```

Create `apps/mobile/lib/features/positions/domain/saved_position.dart`:

```dart
class SavedPosition {
  const SavedPosition({required this.fen});

  final String fen;
}
```

Create `apps/mobile/lib/features/positions/application/positions_controller.dart`:

```dart
import 'package:flutter/foundation.dart';

import '../../../core/storage/local_store.dart';
import '../domain/saved_position.dart';

class PositionsController extends ChangeNotifier {
  PositionsController(this._store);

  final LocalStore _store;
  List<SavedPosition> _positions = const [];

  List<SavedPosition> get positions => _positions;

  Future<void> load() async {
    _positions = (await _store.loadPositions()).map((fen) => SavedPosition(fen: fen)).toList();
    notifyListeners();
  }

  Future<void> saveFen(String fen) async {
    _positions = [SavedPosition(fen: fen), ..._positions.where((item) => item.fen != fen)].take(20).toList();
    await _store.savePositions(_positions.map((item) => item.fen).toList());
    notifyListeners();
  }
}
```

- [ ] **Step 4: Verify**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter analyze
flutter test
```

Expected: analyze and tests pass.

- [ ] **Step 5: Commit**

```powershell
cd D:\js\pikafish_app
git add apps/mobile/lib/core/storage apps/mobile/lib/features/settings apps/mobile/lib/features/positions
git commit -m "feat(mobile): persist settings and positions"
```

## Task 17: End-To-End Fake Engine Validation

**Files:**
- Modify: `docs/deployment/server.md`
- Create: `server/tests/e2e/fakeEngineWebsocket.test.ts`

- [ ] **Step 1: Add fake-engine E2E test**

Create `server/tests/e2e/fakeEngineWebsocket.test.ts`:

```ts
import { describe, expect, it } from 'vitest';
import WebSocket from 'ws';
import { createServer } from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { UciAdapter } from '../../src/uci/uciAdapter.js';
import { SessionManager } from '../../src/sessions/sessionManager.js';
import { WebSocketGateway } from '../../src/gateway/websocketServer.js';
import type { LeaseRequest } from '../../src/engine/enginePool.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fakeEngine = path.resolve(__dirname, '../fixtures/fake-pikafish.cjs');

describe('fake engine websocket e2e', () => {
  it('streams analysis updates through websocket', async () => {
    const httpServer = createServer();
    const updateMs = 80;
    const fakePool = {
      async lease(request: LeaseRequest) {
        const adapter = new UciAdapter({
          bin: process.execPath,
          args: [fakeEngine],
          workdir: path.dirname(fakeEngine),
          evalFile: 'fake.nnue',
          threads: 1,
          hashMb: 16,
          multipv: request.multipv,
          explainMode: request.explainMode,
          onLine: request.onLine
        });
        await adapter.start();
        return adapter;
      }
    };
    const gateway = new WebSocketGateway({
      accessKey: 'secret',
      sessionManager: new SessionManager(fakePool, updateMs)
    });
    gateway.attach(httpServer);
    await new Promise<void>((resolve) => httpServer.listen(0, resolve));
    const address = httpServer.address();
    if (!address || typeof address === 'string') throw new Error('No test port');

    const ws = new WebSocket(`ws://127.0.0.1:${address.port}`);
    const updates: unknown[] = [];
    ws.on('message', (data) => {
      const msg = JSON.parse(data.toString());
      if (msg.type === 'analysis_update') updates.push(msg);
    });

    await new Promise<void>((resolve) => ws.once('open', resolve));
    ws.send(JSON.stringify({ type: 'hello', accessKey: 'secret', clientVersion: 'test' }));
    ws.send(JSON.stringify({ type: 'start_analysis', fen: 'fen w', multipv: 2 }));
    await new Promise((resolve) => setTimeout(resolve, 250));
    ws.close();
    await new Promise<void>((resolve) => httpServer.close(() => resolve()));

    expect(updates.length).toBeGreaterThan(0);
  });
});
```

- [ ] **Step 2: Verify fake E2E**

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/e2e/fakeEngineWebsocket.test.ts
```

Expected: fake engine websocket E2E test passes.

- [ ] **Step 3: Update deployment docs with local fake command**

Append to `docs/deployment/server.md`:

```markdown
## Local Fake Engine Test

Before using the provided Pikafish executable, run:

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/e2e/fakeEngineWebsocket.test.ts
```

This verifies the WebSocket, session, adapter, parser, and aggregator without depending on the real engine package.
```
```

- [ ] **Step 4: Commit**

```powershell
cd D:\js\pikafish_app
git add server/tests/e2e/fakeEngineWebsocket.test.ts docs/deployment/server.md
git commit -m "test(server): validate websocket flow with fake engine"
```

## Task 18: Real Engine Smoke Test Script

**Files:**
- Create: `server/tests/manual/real-engine-smoke.md`

- [ ] **Step 1: Create manual smoke-test instructions**

Create `server/tests/manual/real-engine-smoke.md`:

```markdown
# Real Engine Smoke Test

Use this after the project owner provides the Pikafish executable and `pikafish.nnue`.

1. Copy `.env.example` to `.env`.
2. Set:

```env
ACCESS_KEY=local-test-key
PIKAFISH_BIN=<absolute-path-to-provided-exe>
PIKAFISH_WORKDIR=<directory-containing-exe-and-nnue>
PIKAFISH_EVALFILE=<absolute-path-to-pikafish.nnue>
```

3. Start the server:

```powershell
cd D:\js\pikafish_app\server
npm run dev
```

4. Connect with a WebSocket client and send:

```json
{"type":"hello","accessKey":"local-test-key","clientVersion":"manual"}
```

5. Send:

```json
{"type":"start_analysis","fen":"rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w","multipv":3}
```

Expected:

- Server returns `analysis_state` with `analyzing`.
- Server returns repeated `analysis_update`.
- Each update includes at least one line with `pv`.
- `pvCn` may match UCI fallback until Chinese conversion is improved.
```

- [ ] **Step 2: Commit**

```powershell
cd D:\js\pikafish_app
git add server/tests/manual/real-engine-smoke.md
git commit -m "docs(server): add real engine smoke test"
```

## Task 19: Android Real-Device Validation

**Files:**
- Modify: `docs/deployment/server.md`
- Create: `docs/deployment/android-validation.md`

- [ ] **Step 1: Create Android validation checklist**

Create `docs/deployment/android-validation.md`:

```markdown
# Android MVP Validation

Use an Android real device for MVP acceptance.

## Preconditions

- Test server is reachable from the phone.
- Server has `ACCESS_KEY` configured.
- Server has provided Pikafish executable and `pikafish.nnue`.
- Flutter app is installed with server URL and access key.

## Checklist

- [ ] App opens to the analysis screen.
- [ ] Default Xiangqi starting position renders.
- [ ] User can set server URL.
- [ ] User can set access key.
- [ ] User can choose MultiPV 1, 2, or 3.
- [ ] User can start analysis.
- [ ] App receives `analysis_update`.
- [ ] App displays depth, score, elapsed time, nps, and candidate lines.
- [ ] Candidate line shows Chinese move text or UCI fallback.
- [ ] Candidate arrow displays on board for the first move.
- [ ] User can stop analysis.
- [ ] User can paste a FEN and restart analysis.
- [ ] User can make a legal move and analysis restarts while enabled.
- [ ] User can save and reopen a local position.
```

- [ ] **Step 2: Link validation doc**

Append to `docs/deployment/server.md`:

```markdown
## Android Validation

After the real engine smoke test passes, validate the mobile app with:

```text
docs/deployment/android-validation.md
```
```

- [ ] **Step 3: Commit**

```powershell
cd D:\js\pikafish_app
git add docs/deployment/android-validation.md docs/deployment/server.md
git commit -m "docs: add android mvp validation checklist"
```

## Task 20: Final Verification Pass

**Files:**
- No new files.

- [ ] **Step 1: Run server verification**

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
```

Expected: typecheck and all server tests pass.

- [ ] **Step 2: Run mobile verification**

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter analyze
flutter test
```

Expected: analyze and all Flutter tests pass.

- [ ] **Step 3: Run repository hygiene checks**

```powershell
cd D:\js\pikafish_app
rg -n "\x{FFFD}" .
git status --short
```

Expected:

- No replacement-character matches.
- `git status --short` shows a clean worktree after the final commit.

- [ ] **Step 4: Record remaining manual validation**

If Android real-device validation has not run yet, add a short note to the final response listing it as remaining manual validation. Do not claim Android validation passed unless it was actually run.

- [ ] **Step 5: Commit final verification docs if changed**

```powershell
cd D:\js\pikafish_app
git add docs
git commit -m "docs: record mvp verification notes"
```

Run this commit only if files changed during final verification.

## Execution Notes

- Use the fake engine before the provided real engine. This keeps parser, session, and WebSocket issues separate from engine package issues.
- Keep Chinese move conversion as a fallback in the MVP. The server can initially set `pvCn` equal to UCI text, then improve conversion after the live chain works.
- Do not store real `ACCESS_KEY`, engine executable, or NNUE file in Git.
- If the provided engine package has multiple binaries, choose the server-compatible one through `PIKAFISH_BIN`; do not hard-code a specific CPU build in source.
- If a task uncovers a bug, stop the plan flow and use `superpowers:systematic-debugging`.
