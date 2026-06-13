# 服务端棋谱内容来源实现计划

> **给 agentic worker 的要求：** 必须使用 `superpowers:subagent-driven-development`（推荐）或 `superpowers:executing-plans` 逐任务执行。本计划使用复选框语法追踪进度。

**目标：** 在服务端新增 `.cbf -> .pfc` 转换核心和 CLI 批量发布工具，让线上订阅内容可以从象棋桥 `.cbf` 文件自动生成。

**架构：** 新增 `records/import` 相关模块，分为 CBF 解析、象棋局面走子、PFC 转换、订阅发布四层。第一版只暴露 CLI，后续 Web 后台上传接口复用同一套转换模块。

**技术栈：** Node.js、TypeScript、Vitest、`fast-xml-parser`、现有 `/api/records` 静态订阅接口、现有 PFC JSON 格式。

---

## 文件结构

### 新增文件

- `server/src/xiangqi/xiangqiPosition.ts`
  - 服务端象棋 FEN 解析、写出、UCI 走子、基础校验。
- `server/src/records/import/cbfTypes.ts`
  - CBF 解析后的中间类型。
- `server/src/records/import/cbfParser.ts`
  - 读取 CBF XML，输出 FEN、元数据、走法列表、分支标记和注释。
- `server/src/records/import/cbfMove.ts`
  - CBF 坐标和 UCI 坐标互转。
- `server/src/records/import/cbfToPfcConverter.ts`
  - 把 CBF 中间结构转换为 App 可读取的 PFC JSON。
- `server/src/records/import/onlineRecordImportConfig.ts`
  - 读取 `online-record-import/categories.json`。
- `server/src/records/import/onlineRecordPublisher.ts`
  - 扫描源目录、转换 CBF、生成 `catalog.json`、写出 PFC 和原始文件备份。
- `server/src/records/import/importOnlineRecordsCli.ts`
  - CLI 入口。
- `server/tests/records/import/cbfParser.test.ts`
- `server/tests/records/import/cbfMove.test.ts`
- `server/tests/records/import/cbfToPfcConverter.test.ts`
- `server/tests/records/import/onlineRecordPublisher.test.ts`
- `server/data/online-record-import/categories.json`
- `server/data/online-record-import/sources/中局-五六炮攻杀技巧/五六炮8进4变.cbf`

### 修改文件

- `server/package.json`
  - 增加 `fast-xml-parser` 依赖。
  - 增加 `records:import` 脚本。
- `server/src/uci/chineseMoves.ts`
  - 改为复用 `xiangqiPosition.ts` 的 FEN 和走子能力，避免两套解析逻辑。
- `server/src/config/env.ts`
  - 如果需要，补充 `ONLINE_RECORD_IMPORT_ROOT` 环境变量。
- `plan.md`
  - 标记“服务端 CBF 转 PFC 工具”完成，保留上传 API、Web 后台等未完成项。

---

## Task 1：引入 XML 解析依赖和导入目录样例

**文件：**

- 修改：`server/package.json`
- 创建：`server/data/online-record-import/categories.json`
- 创建：`server/data/online-record-import/sources/中局-五六炮攻杀技巧/五六炮8进4变.cbf`

- [ ] **Step 1：安装 XML 解析依赖**

运行：

```powershell
cd D:\js\pikafish_app\server
npm install fast-xml-parser
```

预期：

- `server/package.json` 增加 `fast-xml-parser`。
- `server/package-lock.json` 更新。

- [ ] **Step 2：添加 CLI 脚本**

在 `server/package.json` 的 `scripts` 中增加：

```json
"records:import": "tsx src/records/import/importOnlineRecordsCli.ts",
"records:import:build": "npm run build && node dist/records/import/importOnlineRecordsCli.js"
```

- [ ] **Step 3：创建导入分类配置**

创建 `server/data/online-record-import/categories.json`：

```json
{
  "version": 1,
  "categories": [
    {
      "id": "cat-midgame-wuliupao",
      "title": "中局-五六炮攻杀技巧",
      "sourceDir": "中局-五六炮攻杀技巧",
      "sortOrder": 10,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false
    }
  ]
}
```

- [ ] **Step 4：创建短 CBF 样例**

创建 `server/data/online-record-import/sources/中局-五六炮攻杀技巧/五六炮8进4变.cbf`：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<ChineseChessRecord Version="1.0">
 <Head>
  <Name>五六炮8进4变</Name>
  <DateCreated>2026-06-13 12:00:00</DateCreated>
  <DateModified>2026-06-13 12:00:00</DateModified>
  <ECCO>A51</ECCO>
  <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
 </Head>
 <MoveList>
  <Move value="00-00" />
  <Move value="77-47"><![CDATA[红方架中炮。]]></Move>
  <Move value="19-27" />
 </MoveList>
</ChineseChessRecord>
```

- [ ] **Step 5：提交**

运行：

```powershell
git add server/package.json server/package-lock.json server/data/online-record-import
git commit -m "新增线上棋谱导入样例目录"
```

---

## Task 2：实现象棋 FEN 和 UCI 走子模块

**文件：**

- 创建：`server/src/xiangqi/xiangqiPosition.ts`
- 修改：`server/src/uci/chineseMoves.ts`
- 测试：`server/tests/records/import/cbfMove.test.ts`

- [ ] **Step 1：先写失败测试**

创建 `server/tests/records/import/cbfMove.test.ts`：

```ts
import { describe, expect, test } from 'vitest';

import { applyUciMoveToFen, parseFenBoard, writeFenBoard } from '../../../src/xiangqi/xiangqiPosition.js';
import { cbfMoveToUci } from '../../../src/records/import/cbfMove.js';

describe('CBF move and Xiangqi position helpers', () => {
  test('converts CBF coordinates to UCI coordinates', () => {
    expect(cbfMoveToUci('77-57')).toBe('h2f2');
    expect(cbfMoveToUci('19-27')).toBe('b0c2');
  });

  test('applies a UCI move and toggles side to move', () => {
    const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    expect(applyUciMoveToFen(fen, 'h2e2')).toBe(
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b'
    );
  });

  test('rejects a move whose source square is empty', () => {
    const fen = '9/9/9/9/9/9/9/9/9/9 w';

    expect(() => applyUciMoveToFen(fen, 'h2e2')).toThrow('source square is empty');
  });

  test('round-trips a FEN board', () => {
    const board = parseFenBoard('9/9/9/9/9/9/9/9/9/9');
    expect(writeFenBoard(board)).toBe('9/9/9/9/9/9/9/9/9/9');
  });
});
```

- [ ] **Step 2：运行测试确认失败**

运行：

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/records/import/cbfMove.test.ts
```

预期：

- 失败，原因是 `xiangqiPosition.ts` 和 `cbfMove.ts` 不存在。

- [ ] **Step 3：实现 `xiangqiPosition.ts`**

创建 `server/src/xiangqi/xiangqiPosition.ts`，至少导出：

```ts
export type SideToMove = 'w' | 'b';

export interface FenPosition {
  board: Array<Array<string | null>>;
  sideToMove: SideToMove;
}

export function parseFenPosition(fen: string): FenPosition;
export function parseFenBoard(boardText: string): Array<Array<string | null>>;
export function writeFenPosition(position: FenPosition): string;
export function writeFenBoard(board: Array<Array<string | null>>): string;
export function applyUciMoveToFen(fen: string, move: string): string;
export function applyUciMove(position: FenPosition, move: string): FenPosition;
```

实现要求：

- 支持 2 字段和 6 字段 FEN。
- 输出统一为 2 字段 FEN。
- 棋盘必须 10 行、每行 9 列。
- UCI 格式必须是 `/^[a-i][0-9][a-i][0-9]$/`。
- 起点无棋子时抛出 `source square is empty`。
- 走子后切换 `w/b`。

- [ ] **Step 4：实现 `cbfMove.ts`**

创建 `server/src/records/import/cbfMove.ts`：

```ts
export function cbfMoveToUci(value: string): string {
  const match = /^([0-8])([0-9])-([0-8])([0-9])$/.exec(value);
  if (match === null) {
    throw new Error(`Invalid CBF move value: ${value}`);
  }

  const [, fromXText, fromYText, toXText, toYText] = match;
  const fromX = Number.parseInt(fromXText!, 10);
  const fromY = Number.parseInt(fromYText!, 10);
  const toX = Number.parseInt(toXText!, 10);
  const toY = Number.parseInt(toYText!, 10);

  if (fromY > 9 || toY > 9) {
    throw new Error(`Invalid CBF move value: ${value}`);
  }

  return `${fileName(fromX)}${9 - fromY}${fileName(toX)}${9 - toY}`;
}

function fileName(file: number): string {
  return String.fromCharCode(97 + file);
}
```

- [ ] **Step 5：让中文招法模块复用新走子模块**

修改 `server/src/uci/chineseMoves.ts`：

- 保留对外函数 `uciToChineseMove` 和 `pvToChineseMoves`。
- 内部 FEN 解析和连续走子改为使用 `server/src/xiangqi/xiangqiPosition.ts`。
- 不改变现有接口输出。

- [ ] **Step 6：运行测试**

运行：

```powershell
npm test -- tests/records/import/cbfMove.test.ts
npm test -- tests/uci
```

如果 `tests/uci` 目录不存在，改运行：

```powershell
npm test
```

- [ ] **Step 7：提交**

运行：

```powershell
git add server/src/xiangqi server/src/records/import/cbfMove.ts server/src/uci/chineseMoves.ts server/tests/records/import/cbfMove.test.ts
git commit -m "新增服务端象棋走子工具"
```

---

## Task 3：实现 CBF XML 解析器

**文件：**

- 创建：`server/src/records/import/cbfTypes.ts`
- 创建：`server/src/records/import/cbfParser.ts`
- 测试：`server/tests/records/import/cbfParser.test.ts`

- [ ] **Step 1：写失败测试**

创建 `server/tests/records/import/cbfParser.test.ts`：

```ts
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { parseCbf } from '../../../src/records/import/cbfParser.js';

describe('parseCbf', () => {
  test('parses CBF head, moves, branch flags, and comments', async () => {
    const raw = await readFile(
      join('data', 'online-record-import', 'sources', '中局-五六炮攻杀技巧', '五六炮8进4变.cbf'),
      'utf8'
    );

    const record = parseCbf(raw, '五六炮8进4变.cbf');

    expect(record.name).toBe('五六炮8进4变');
    expect(record.initialFen).toContain('RNBAKABNR w');
    expect(record.moves).toHaveLength(3);
    expect(record.moves[0]).toMatchObject({ value: '00-00' });
    expect(record.moves[1]).toMatchObject({
      value: '77-47',
      comment: '红方架中炮。',
      branch: false,
      end: false
    });
  });

  test('reports missing FEN with file context', () => {
    const raw = '<ChineseChessRecord><Head></Head><MoveList /></ChineseChessRecord>';

    expect(() => parseCbf(raw, 'bad.cbf')).toThrow('bad.cbf: CBF missing Head/FEN');
  });
});
```

- [ ] **Step 2：运行测试确认失败**

运行：

```powershell
npm test -- tests/records/import/cbfParser.test.ts
```

预期：

- 失败，原因是解析器不存在。

- [ ] **Step 3：定义中间类型**

创建 `server/src/records/import/cbfTypes.ts`：

```ts
export interface ParsedCbfRecord {
  name: string;
  initialFen: string;
  dateCreated: string | null;
  dateModified: string | null;
  ecco: string | null;
  moves: ParsedCbfMove[];
}

export interface ParsedCbfMove {
  value: string;
  branch: boolean;
  end: boolean;
  comment: string;
}
```

- [ ] **Step 4：实现 XML 解析**

创建 `server/src/records/import/cbfParser.ts`：

实现要求：

- 使用 `fast-xml-parser`。
- 开启属性解析，确保能读取 `value`、`branch`、`end`。
- 保留 CDATA 内容。
- 单个 `Move` 和多个 `Move` 都要归一化为数组。
- `Name` 为空时返回空字符串，不在解析层直接用文件名兜底。
- 缺少 `Head/FEN` 时抛出 `<fileName>: CBF missing Head/FEN`。

建议导出：

```ts
export function parseCbf(rawXml: string, fileName: string): ParsedCbfRecord;
```

- [ ] **Step 5：运行测试**

运行：

```powershell
npm test -- tests/records/import/cbfParser.test.ts
```

预期：

- 通过。

- [ ] **Step 6：提交**

运行：

```powershell
git add server/src/records/import/cbfTypes.ts server/src/records/import/cbfParser.ts server/tests/records/import/cbfParser.test.ts
git commit -m "新增 CBF XML 解析器"
```

---

## Task 4：实现 CBF 到 PFC 转换器

**文件：**

- 创建：`server/src/records/import/cbfToPfcConverter.ts`
- 测试：`server/tests/records/import/cbfToPfcConverter.test.ts`

- [ ] **Step 1：写短 CBF 转换测试**

创建 `server/tests/records/import/cbfToPfcConverter.test.ts`：

```ts
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { parseCbf } from '../../../src/records/import/cbfParser.js';
import { convertCbfToPfc } from '../../../src/records/import/cbfToPfcConverter.js';

describe('convertCbfToPfc', () => {
  test('converts a short CBF file into App PFC JSON', async () => {
    const raw = await readFile(
      join('data', 'online-record-import', 'sources', '中局-五六炮攻杀技巧', '五六炮8进4变.cbf'),
      'utf8'
    );
    const cbf = parseCbf(raw, '五六炮8进4变.cbf');

    const pfc = convertCbfToPfc(cbf, {
      recordId: 'rec-midgame-wuliupao-test',
      categoryId: 'cat-midgame-wuliupao',
      title: '五六炮8进4变',
      version: 1,
      checksum: 'sha256:test',
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(pfc.format).toBe('pikafish.pfc');
    expect(pfc.pfcVersion).toBe(1);
    expect(pfc.source).toBe('subscription');
    expect(pfc.remoteRecordId).toBe('rec-midgame-wuliupao-test');
    expect(pfc.remoteVersion).toBe(1);
    expect(pfc.nodes).toHaveLength(3);
    expect(pfc.nodes[1]).toMatchObject({
      parentId: 'root',
      moveUci: 'h2e2',
      moveText: '炮二平五',
      comment: '红方架中炮。'
    });
  });
});
```

- [ ] **Step 2：运行测试确认失败**

运行：

```powershell
npm test -- tests/records/import/cbfToPfcConverter.test.ts
```

预期：

- 失败，原因是转换器不存在。

- [ ] **Step 3：实现 PFC 类型和转换函数**

创建 `server/src/records/import/cbfToPfcConverter.ts`：

建议导出：

```ts
export interface PfcNodeJson {
  id: string;
  parentId: string | null;
  ply: number;
  beforeFen: string | null;
  afterFen: string;
  moveUci: string | null;
  moveText: string;
  comment: string;
  children: string[];
  mainChildId: string | null;
}

export interface PfcRecordJson {
  format: 'pikafish.pfc';
  pfcVersion: 1;
  type: 'xiangqi_game';
  id: string;
  title: string;
  createdAt: string;
  updatedAt: string;
  initialFen: string;
  rootNodeId: string;
  currentNodeId: string;
  source: 'subscription';
  remoteRecordId: string;
  remoteCategoryId: string;
  remoteVersion: number;
  remoteChecksum: string;
  nodes: PfcNodeJson[];
}

export interface ConvertCbfToPfcOptions {
  recordId: string;
  categoryId: string;
  title: string;
  version: number;
  checksum: string;
  now: Date;
}

export function convertCbfToPfc(record: ParsedCbfRecord, options: ConvertCbfToPfcOptions): PfcRecordJson;
```

实现要求：

- root 节点 ID 固定为 `root`。
- root 的 `afterFen` 是 CBF 初始 FEN 的 2 字段形式。
- 跳过 `00-00`。
- 每个真实走法节点 ID 使用 `n1`、`n2`、`n3`。
- `beforeFen` 是走子前局面。
- `afterFen` 是走子后局面。
- `moveUci` 来自 `cbfMoveToUci`。
- `moveText` 使用 `uciToChineseMove(beforeFen, moveUci)`。
- `comment` 来自 CBF 注释。
- `children` 按出现顺序维护。
- `mainChildId` 使用第一个 child。
- 分支栈使用设计文档中的 `branch/end` 规则。
- 转换错误要带 `moveIndex` 和 `value`。

- [ ] **Step 4：补充分支测试**

在 `cbfToPfcConverter.test.ts` 追加：

```ts
test('preserves CBF branches as PFC children', () => {
  const cbf = parseCbf(
    `<?xml version="1.0" encoding="UTF-8"?>
    <ChineseChessRecord Version="1.0">
      <Head>
        <Name>分支测试</Name>
        <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
      </Head>
      <MoveList>
        <Move value="00-00" />
        <Move value="77-47" branch="1" />
        <Move value="19-27" end="1" />
        <Move value="17-27" />
      </MoveList>
    </ChineseChessRecord>`,
    'branch.cbf'
  );

  const pfc = convertCbfToPfc(cbf, {
    recordId: 'rec-branch',
    categoryId: 'cat-midgame-wuliupao',
    title: '分支测试',
    version: 1,
    checksum: 'sha256:branch',
    now: new Date('2026-06-13T12:00:00.000+08:00')
  });

  const root = pfc.nodes.find((node) => node.id === 'root')!;
  expect(root.children).toEqual(['n1', 'n3']);
  expect(root.mainChildId).toBe('n1');
});
```

- [ ] **Step 5：运行测试**

运行：

```powershell
npm test -- tests/records/import/cbfToPfcConverter.test.ts
```

- [ ] **Step 6：提交**

运行：

```powershell
git add server/src/records/import/cbfToPfcConverter.ts server/tests/records/import/cbfToPfcConverter.test.ts
git commit -m "新增 CBF 到 PFC 转换器"
```

---

## Task 5：实现导入配置读取器

**文件：**

- 创建：`server/src/records/import/onlineRecordImportConfig.ts`
- 测试：`server/tests/records/import/onlineRecordPublisher.test.ts`

- [ ] **Step 1：先写配置读取失败测试**

创建或追加 `server/tests/records/import/onlineRecordPublisher.test.ts`：

```ts
import { mkdir, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { loadOnlineRecordImportConfig } from '../../../src/records/import/onlineRecordImportConfig.js';

describe('online record import config', () => {
  test('loads category import config', async () => {
    const root = join(tmpdir(), `record-import-${Date.now()}-${Math.random()}`);
    await mkdir(root, { recursive: true });
    await writeFile(
      join(root, 'categories.json'),
      JSON.stringify({
        version: 1,
        categories: [
          {
            id: 'cat-midgame-wuliupao',
            title: '中局-五六炮攻杀技巧',
            sourceDir: '中局-五六炮攻杀技巧',
            sortOrder: 10,
            accessTier: 'free',
            entitlementKey: null,
            locked: false
          }
        ]
      })
    );

    const config = await loadOnlineRecordImportConfig(root);

    expect(config.categories).toHaveLength(1);
    expect(config.categories[0]).toMatchObject({
      id: 'cat-midgame-wuliupao',
      sourceDir: '中局-五六炮攻杀技巧'
    });
  });
});
```

- [ ] **Step 2：运行测试确认失败**

运行：

```powershell
npm test -- tests/records/import/onlineRecordPublisher.test.ts
```

预期：

- 失败，原因是配置读取器不存在。

- [ ] **Step 3：实现配置读取器**

创建 `server/src/records/import/onlineRecordImportConfig.ts`：

实现要求：

- 使用 `zod` 校验。
- `version` 只能为 `1`。
- 分类 `id` 唯一。
- `sourceDir` 不能绝对路径，不能包含 `..`。
- 返回排序后的 categories。

建议导出：

```ts
export interface OnlineRecordImportCategory {
  id: string;
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
}

export interface OnlineRecordImportConfig {
  version: 1;
  categories: OnlineRecordImportCategory[];
}

export async function loadOnlineRecordImportConfig(root: string): Promise<OnlineRecordImportConfig>;
```

- [ ] **Step 4：运行测试**

运行：

```powershell
npm test -- tests/records/import/onlineRecordPublisher.test.ts
```

- [ ] **Step 5：提交**

运行：

```powershell
git add server/src/records/import/onlineRecordImportConfig.ts server/tests/records/import/onlineRecordPublisher.test.ts
git commit -m "新增线上棋谱导入配置读取"
```

---

## Task 6：实现订阅发布器和版本状态

**文件：**

- 创建：`server/src/records/import/onlineRecordPublisher.ts`
- 修改：`server/tests/records/import/onlineRecordPublisher.test.ts`

- [ ] **Step 1：写发布器测试**

在 `onlineRecordPublisher.test.ts` 追加：

```ts
import { readFile } from 'node:fs/promises';

import { publishOnlineRecords } from '../../../src/records/import/onlineRecordPublisher.js';

test('publishes CBF files into catalog, PFC files, originals, and import state', async () => {
  const fixtureRoot = join(tmpdir(), `record-publish-${Date.now()}-${Math.random()}`);
  const importRoot = join(fixtureRoot, 'import');
  const outputRoot = join(fixtureRoot, 'online-records');
  const sourceDir = join(importRoot, 'sources', '中局-五六炮攻杀技巧');
  await mkdir(sourceDir, { recursive: true });
  await writeFile(
    join(importRoot, 'categories.json'),
    JSON.stringify({
      version: 1,
      categories: [
        {
          id: 'cat-midgame-wuliupao',
          title: '中局-五六炮攻杀技巧',
          sourceDir: '中局-五六炮攻杀技巧',
          sortOrder: 10,
          accessTier: 'free',
          entitlementKey: null,
          locked: false
        }
      ]
    })
  );
  await writeFile(
    join(sourceDir, '五六炮8进4变.cbf'),
    `<?xml version="1.0" encoding="UTF-8"?>
    <ChineseChessRecord Version="1.0">
      <Head>
        <Name>五六炮8进4变</Name>
        <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
      </Head>
      <MoveList>
        <Move value="00-00" />
        <Move value="77-47" />
      </MoveList>
    </ChineseChessRecord>`
  );

  const result = await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date('2026-06-13T12:00:00.000+08:00')
  });

  expect(result.successCount).toBe(1);
  expect(result.failureCount).toBe(0);

  const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
  expect(catalog.categories).toHaveLength(1);
  expect(catalog.records).toHaveLength(1);
  expect(catalog.records[0]).toMatchObject({
    categoryId: 'cat-midgame-wuliupao',
    title: '五六炮8进4变',
    version: 1,
    accessTier: 'free',
    locked: false
  });

  const pfc = JSON.parse(await readFile(join(outputRoot, catalog.records[0].pfcPath), 'utf8'));
  expect(pfc.format).toBe('pikafish.pfc');
  expect(pfc.remoteRecordId).toBe(catalog.records[0].id);

  const state = JSON.parse(await readFile(join(outputRoot, 'import-state.json'), 'utf8'));
  expect(state.records[catalog.records[0].id].publishedVersion).toBe(1);
});
```

- [ ] **Step 2：运行测试确认失败**

运行：

```powershell
npm test -- tests/records/import/onlineRecordPublisher.test.ts
```

- [ ] **Step 3：实现发布器**

创建 `server/src/records/import/onlineRecordPublisher.ts`。

建议导出：

```ts
export interface PublishOnlineRecordsOptions {
  importRoot: string;
  outputRoot: string;
  now: Date;
}

export interface PublishOnlineRecordsResult {
  categoryCount: number;
  successCount: number;
  failureCount: number;
  failures: Array<{ sourcePath: string; message: string }>;
}

export async function publishOnlineRecords(options: PublishOnlineRecordsOptions): Promise<PublishOnlineRecordsResult>;
```

实现要求：

- 读取导入配置。
- 扫描每个分类 `sourceDir` 下的 `.cbf` 文件，不递归。
- 以分类 `sortOrder` 和文件名排序。
- 生成稳定 `recordId`。
- 计算源文件 `sha256:<hex>`。
- 读取旧 `import-state.json`。
- 内容没变版本不变，内容变了版本 +1。
- 写出临时目录，例如 `${outputRoot}.tmp-${Date.now()}`。
- 全部成功后再替换正式输出目录。
- 输出：
  - `catalog.json`
  - `import-state.json`
  - `pfc/<recordId>.pfc`
  - `original/<recordId>.cbf`

- [ ] **Step 4：补充版本递增测试**

在 `onlineRecordPublisher.test.ts` 追加：

```ts
test('keeps version for unchanged source and increments for changed source', async () => {
  const fixtureRoot = join(tmpdir(), `record-version-${Date.now()}-${Math.random()}`);
  const importRoot = join(fixtureRoot, 'import');
  const outputRoot = join(fixtureRoot, 'online-records');
  const sourceDir = join(importRoot, 'sources', '中局-五六炮攻杀技巧');
  await mkdir(sourceDir, { recursive: true });
  await writeFile(
    join(importRoot, 'categories.json'),
    JSON.stringify({
      version: 1,
      categories: [
        {
          id: 'cat-midgame-wuliupao',
          title: '中局-五六炮攻杀技巧',
          sourceDir: '中局-五六炮攻杀技巧',
          sortOrder: 10,
          accessTier: 'free',
          entitlementKey: null,
          locked: false
        }
      ]
    })
  );

  const sourcePath = join(sourceDir, '五六炮8进4变.cbf');
  const writeSource = async (comment: string) => {
    await writeFile(
      sourcePath,
      `<?xml version="1.0" encoding="UTF-8"?>
      <ChineseChessRecord Version="1.0">
        <Head>
          <Name>五六炮8进4变</Name>
          <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
        </Head>
        <MoveList>
          <Move value="00-00" />
          <Move value="77-47"><![CDATA[${comment}]]></Move>
        </MoveList>
      </ChineseChessRecord>`
    );
  };

  const readVersion = async () => {
    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    return catalog.records[0].version;
  };

  await writeSource('第一次发布');
  await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date('2026-06-13T12:00:00.000+08:00')
  });
  expect(await readVersion()).toBe(1);

  await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date('2026-06-13T12:10:00.000+08:00')
  });
  expect(await readVersion()).toBe(1);

  await writeSource('内容已修改');
  await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date('2026-06-13T12:20:00.000+08:00')
  });
  expect(await readVersion()).toBe(2);
});
```

- [ ] **Step 5：补充失败不覆盖测试**

追加测试：

```ts
test('does not replace previous output when one CBF file fails', async () => {
  const fixtureRoot = join(tmpdir(), `record-failure-${Date.now()}-${Math.random()}`);
  const importRoot = join(fixtureRoot, 'import');
  const outputRoot = join(fixtureRoot, 'online-records');
  const sourceDir = join(importRoot, 'sources', '中局-五六炮攻杀技巧');
  await mkdir(sourceDir, { recursive: true });
  await writeFile(
    join(importRoot, 'categories.json'),
    JSON.stringify({
      version: 1,
      categories: [
        {
          id: 'cat-midgame-wuliupao',
          title: '中局-五六炮攻杀技巧',
          sourceDir: '中局-五六炮攻杀技巧',
          sortOrder: 10,
          accessTier: 'free',
          entitlementKey: null,
          locked: false
        }
      ]
    })
  );

  await writeFile(
    join(sourceDir, '合法棋谱.cbf'),
    `<?xml version="1.0" encoding="UTF-8"?>
    <ChineseChessRecord Version="1.0">
      <Head>
        <Name>合法棋谱</Name>
        <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
      </Head>
      <MoveList>
        <Move value="00-00" />
        <Move value="77-47" />
      </MoveList>
    </ChineseChessRecord>`
  );

  const firstResult = await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date('2026-06-13T12:00:00.000+08:00')
  });
  expect(firstResult.failureCount).toBe(0);
  const previousCatalog = await readFile(join(outputRoot, 'catalog.json'), 'utf8');

  await writeFile(
    join(sourceDir, '非法棋谱.cbf'),
    `<?xml version="1.0" encoding="UTF-8"?>
    <ChineseChessRecord Version="1.0">
      <Head>
        <Name>非法棋谱</Name>
        <FEN>9/9/9/9/9/9/9/9/9/9 w - - 0 1</FEN>
      </Head>
      <MoveList>
        <Move value="00-00" />
        <Move value="77-47" />
      </MoveList>
    </ChineseChessRecord>`
  );

  const secondResult = await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date('2026-06-13T12:20:00.000+08:00')
  });
  expect(secondResult.failureCount).toBe(1);
  expect(await readFile(join(outputRoot, 'catalog.json'), 'utf8')).toBe(previousCatalog);
});
```

- [ ] **Step 6：运行测试**

运行：

```powershell
npm test -- tests/records/import/onlineRecordPublisher.test.ts
```

- [ ] **Step 7：提交**

运行：

```powershell
git add server/src/records/import/onlineRecordPublisher.ts server/tests/records/import/onlineRecordPublisher.test.ts
git commit -m "新增线上棋谱发布器"
```

---

## Task 7：实现 CLI 入口

**文件：**

- 创建：`server/src/records/import/importOnlineRecordsCli.ts`
- 修改：`server/src/config/env.ts`
- 测试：可用发布器测试覆盖核心逻辑，本任务补命令级 smoke test。

- [ ] **Step 1：实现 CLI**

创建 `server/src/records/import/importOnlineRecordsCli.ts`：

```ts
import 'dotenv/config';

import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

import { loadEnv } from '../../config/env.js';
import { publishOnlineRecords } from './onlineRecordPublisher.js';

export async function runImportOnlineRecordsCli(
  writeLine: (message: string) => void = console.log,
  writeError: (message: string) => void = console.error
): Promise<number> {
  const env = loadEnv();
  const importRoot = resolve(env.ONLINE_RECORD_IMPORT_ROOT ?? 'data/online-record-import');
  const outputRoot = resolve(env.ONLINE_RECORD_ROOT);

  const result = await publishOnlineRecords({
    importRoot,
    outputRoot,
    now: new Date()
  });

  writeLine('线上棋谱导入完成');
  writeLine(`分类: ${result.categoryCount}`);
  writeLine(`成功: ${result.successCount}`);
  writeLine(`失败: ${result.failureCount}`);

  for (const failure of result.failures) {
    writeError(`- ${failure.sourcePath}: ${failure.message}`);
  }

  return result.failureCount === 0 ? 0 : 1;
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  runImportOnlineRecordsCli().then((code) => {
    process.exitCode = code;
  });
}
```

- [ ] **Step 2：补充环境变量**

修改 `server/src/config/env.ts`：

- 增加 `ONLINE_RECORD_IMPORT_ROOT`，类型为可选字符串。
- 默认不需要写死，CLI 中用 `data/online-record-import` 兜底。

- [ ] **Step 3：运行 CLI**

运行：

```powershell
cd D:\js\pikafish_app\server
npm run records:import
```

预期：

```text
线上棋谱导入完成
分类: 1
成功: 1
失败: 0
```

- [ ] **Step 4：确认服务端接口可读生成结果**

运行：

```powershell
npm test -- tests/records/onlineRecordCatalog.test.ts tests/http/recordRoutes.test.ts
```

预期：

- 通过。

- [ ] **Step 5：提交**

运行：

```powershell
git add server/src/records/import/importOnlineRecordsCli.ts server/src/config/env.ts server/data/online-records server/package.json server/package-lock.json
git commit -m "新增线上棋谱导入 CLI"
```

注意：

- 如果 `server/data/online-records/catalog.json` 当前有用户测试改动，不要误提交无关版本号变化。
- 只提交 CLI 生成且确认需要保留的样例发布结果。

---

## Task 8：补充长 CBF 样本回归测试

**文件：**

- 修改：`server/tests/records/import/cbfToPfcConverter.test.ts`
- 创建：`server/tests/fixtures/cbf/branching-with-comments.cbf`

- [ ] **Step 1：创建带分支和注释的测试 fixture**

创建：

```text
server/tests/fixtures/cbf/branching-with-comments.cbf
```

内容：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<ChineseChessRecord Version="1.0">
  <Head>
    <Name>分支注释测试</Name>
    <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
  </Head>
  <MoveList>
    <Move value="00-00" />
    <Move value="77-47" branch="1"><![CDATA[主线架中炮。]]></Move>
    <Move value="19-27" />
    <Move value="70-62" end="1"><![CDATA[红马跳出。]]></Move>
    <Move value="71-62" branch="1"><![CDATA[另一种红马选择。]]></Move>
    <Move value="17-27" end="1" />
    <Move value="17-25" />
  </MoveList>
</ChineseChessRecord>
```

- [ ] **Step 2：写长样本测试**

在 `cbfToPfcConverter.test.ts` 追加：

```ts
test('preserves comments and multi-branch structure from a branching CBF fixture', async () => {
  const raw = await readFile(join('tests', 'fixtures', 'cbf', 'branching-with-comments.cbf'), 'utf8');
  const cbf = parseCbf(raw, 'branching-with-comments.cbf');

  const pfc = convertCbfToPfc(cbf, {
    recordId: 'rec-long-branching',
    categoryId: 'cat-midgame-wuliupao',
    title: '长分支测试',
    version: 1,
    checksum: 'sha256:long',
    now: new Date('2026-06-13T12:00:00.000+08:00')
  });

  const commentCount = pfc.nodes.filter((node) => node.comment.length > 0).length;
  const maxChildren = Math.max(...pfc.nodes.map((node) => node.children.length));

  expect(pfc.nodes.length).toBeGreaterThan(8);
  expect(commentCount).toBeGreaterThanOrEqual(2);
  expect(maxChildren).toBeGreaterThanOrEqual(2);
});
```

- [ ] **Step 3：运行测试**

运行：

```powershell
npm test -- tests/records/import/cbfToPfcConverter.test.ts
```

- [ ] **Step 4：提交**

运行：

```powershell
git add server/tests/records/import/cbfToPfcConverter.test.ts server/tests/fixtures/cbf
git commit -m "补充 CBF 分支转换回归测试"
```

---

## Task 9：更新总计划清单

**文件：**

- 修改：`plan.md`

- [ ] **Step 1：更新 `plan.md`**

把“服务端 CBF 转 PFC 工具”改为完成：

```markdown
- ✅ 服务端 CBF 转 PFC 工具：后台上传 `.cbf` 后生成 App 可读 `.pfc`
```

保留未完成项：

```markdown
- ❌ Web 后台上传 `.cbf` 并管理分类
- ❌ 服务端 HTTP 上传接口
- ❌ 订阅棋谱权限和购买状态接入
- ❌ 线上棋谱多级分类
- ❌ CBR、XQF、PGN 等其他格式转换
```

- [ ] **Step 2：运行全量服务端检查**

运行：

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
npm run records:import
npm run deploy:probe
```

如果 `deploy:probe` 需要服务端运行，则先启动：

```powershell
npm run dev
```

或只运行转换相关验证：

```powershell
npm run typecheck
npm test
npm run records:import
```

- [ ] **Step 3：提交**

运行：

```powershell
git add plan.md docs/superpowers/specs/2026-06-13-server-record-source-design.md docs/superpowers/plans/2026-06-13-server-record-source-implementation.md
git commit -m "更新服务端棋谱来源计划"
```

---

## 最终验收

完成所有任务后运行：

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
npm run records:import
npm run build
```

然后启动服务端：

```powershell
npm run dev
```

打开浏览器或用 PowerShell 测试：

```powershell
Invoke-RestMethod -Uri "http://127.0.0.1:8787/api/records/categories" -Headers @{"x-access-key"="你的AccessKey"}
Invoke-RestMethod -Uri "http://127.0.0.1:8787/api/records/categories/cat-midgame-wuliupao/records" -Headers @{"x-access-key"="你的AccessKey"}
Invoke-RestMethod -Uri "http://127.0.0.1:8787/api/records/records/<recordId>/download" -Headers @{"x-access-key"="你的AccessKey"}
```

App 侧测试：

1. 启动服务端。
2. App 设置线上服务器地址。
3. 打开“线上订阅”。
4. 进入“中局-五六炮攻杀技巧”。
5. 下载由 CBF 转换生成的棋谱。
6. 到“打开棋谱 -> 已保存”确认棋谱存在。
7. 打开棋谱，进入“导航”，确认主线、分支和注释存在。

---

## 实现注意事项

- 不要把 CBF 解析逻辑放到 App 端。
- 不要改现有 `/api/records` 响应结构。
- 不要提交用户本地测试时临时改动的 `catalog.json` 版本号，除非它是 CLI 重新生成并确认需要保留的发布结果。
- 任何路径拼接都必须校验不能逃出导入根目录或发布根目录。
- 转换失败时不能覆盖旧 `catalog.json`。
- PFC 必须保持 App 当前 `PfcCodec` 可读。
