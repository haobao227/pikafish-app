# 阶段 4 Web 总后台 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 新增 Web 总后台和服务端管理 API，跑通“后台登录 -> 管理分类 -> 上传 CBF -> 发布 PFC -> App 订阅下载”的第一轮闭环。

**Architecture:** 后台前端放在 `apps/admin`，使用 React + Vite + TypeScript；后台管理 API 放在 `server/src/admin`，沿用当前 Node 原生 `http` handler 风格。第一轮继续使用文件存储，复用现有 `onlineRecordPublisher`，为后续用户 Key、权限、购买状态、统计看板保留清晰入口。

**Tech Stack:** Node.js、TypeScript、Vitest、Zod、React、Vite、浏览器 Fetch、现有 PFC/CBF 转换模块。

---

## 文件结构规划

### Server 新增文件

- `server/src/admin/adminAuth.ts`
  - 校验 `x-admin-token`，返回管理员身份。
- `server/src/admin/adminResponse.ts`
  - 后台 API 统一 JSON 成功/错误响应。
- `server/src/admin/adminBody.ts`
  - 读取 JSON body、限制 body 大小。
- `server/src/admin/adminAuditLog.ts`
  - 写入后台操作日志 `server/data/admin/audit-log.jsonl`。
- `server/src/admin/adminRoutes.ts`
  - `/api/admin/*` 路由入口。
- `server/src/admin/overview/adminOverviewService.ts`
  - 后台首页概览数据。
- `server/src/admin/records/recordSourceRepository.ts`
  - 分类配置和源 `.cbf` 文件读写。
- `server/src/admin/records/recordAdminService.ts`
  - 分类管理、上传、删除、发布编排。
- `server/src/admin/records/recordAdminRoutes.ts`
  - 棋谱后台相关 HTTP 路由。

### Server 修改文件

- `server/src/config/env.ts`
  - 增加 `ADMIN_TOKEN` 和 `ADMIN_DATA_ROOT`。
- `server/src/index.ts`
  - 串接 `createAdminRequestHandler`，放在公开订阅路由之前或之后均可，但必须只处理 `/api/admin/`。
- `server/.env.example`
  - 增加中文注释和后台配置示例。
- `server/package.json`
  - 第一轮无需新增依赖；若后续前端 workspace 再独立管理。

### Server 测试文件

- `server/tests/admin/adminAuth.test.ts`
- `server/tests/admin/recordSourceRepository.test.ts`
- `server/tests/admin/recordAdminService.test.ts`
- `server/tests/http/adminRoutes.test.ts`

### Admin 前端新增文件

- `apps/admin/package.json`
- `apps/admin/tsconfig.json`
- `apps/admin/vite.config.ts`
- `apps/admin/index.html`
- `apps/admin/src/main.tsx`
- `apps/admin/src/App.tsx`
- `apps/admin/src/api/adminApi.ts`
- `apps/admin/src/auth/adminSession.ts`
- `apps/admin/src/components/AdminLayout.tsx`
- `apps/admin/src/pages/LoginPage.tsx`
- `apps/admin/src/pages/DashboardPage.tsx`
- `apps/admin/src/pages/RecordsPage.tsx`
- `apps/admin/src/pages/PlaceholderPage.tsx`
- `apps/admin/src/styles.css`

### 文档修改

- `docs/project-context.md`
  - 标记阶段 4 进入实现。
- `docs/deployment/admin-console.md`
  - 新增后台本地启动和部署说明。
- `plan.md`
  - 更新阶段 4 任务状态。注意当前文件历史上可能存在编码问题，修改时必须用 UTF-8。

---

## Task 1：Server 后台环境变量、认证和响应基础

**Files:**

- Modify: `server/src/config/env.ts`
- Modify: `server/.env.example`
- Create: `server/src/admin/adminAuth.ts`
- Create: `server/src/admin/adminResponse.ts`
- Create: `server/src/admin/adminBody.ts`
- Test: `server/tests/admin/adminAuth.test.ts`

- [ ] **Step 1：写后台认证失败/成功测试**

创建 `server/tests/admin/adminAuth.test.ts`：

```ts
import { describe, expect, test } from 'vitest';

import { authenticateAdminRequest } from '../../src/admin/adminAuth.js';

describe('admin auth', () => {
  test('rejects missing admin token', () => {
    const request = new Request('http://localhost/api/admin/me');

    expect(authenticateAdminRequest(request.headers, 'secret-admin')).toEqual({
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    });
  });

  test('rejects wrong admin token', () => {
    const request = new Request('http://localhost/api/admin/me', {
      headers: { 'x-admin-token': 'wrong' }
    });

    expect(authenticateAdminRequest(request.headers, 'secret-admin')).toEqual({
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    });
  });

  test('accepts correct admin token', () => {
    const request = new Request('http://localhost/api/admin/me', {
      headers: { 'x-admin-token': 'secret-admin' }
    });

    expect(authenticateAdminRequest(request.headers, 'secret-admin')).toEqual({
      ok: true,
      admin: { name: 'admin' }
    });
  });
});
```

- [ ] **Step 2：运行测试确认失败**

Run:

```powershell
cd D:\js\pikafish_app\server
npm test -- tests/admin/adminAuth.test.ts
```

Expected:

```text
FAIL ... Cannot find module '../../src/admin/adminAuth.js'
```

- [ ] **Step 3：实现 `adminAuth.ts`**

创建 `server/src/admin/adminAuth.ts`：

```ts
export interface AdminIdentity {
  name: 'admin';
}

export type AdminAuthResult =
  | { ok: true; admin: AdminIdentity }
  | { ok: false; code: 'ADMIN_UNAUTHORIZED'; message: string };

export function authenticateAdminRequest(headers: Headers, adminToken: string): AdminAuthResult {
  if (headers.get('x-admin-token') !== adminToken) {
    return {
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    };
  }

  return {
    ok: true,
    admin: { name: 'admin' }
  };
}
```

- [ ] **Step 4：实现后台响应工具**

创建 `server/src/admin/adminResponse.ts`：

```ts
import type { ServerResponse } from 'node:http';

import { writeJson } from '../http/httpResponse.js';

export interface AdminErrorBody {
  ok: false;
  code: string;
  message: string;
  details?: unknown;
}

export function writeAdminOk(response: ServerResponse, body: Record<string, unknown> = {}): void {
  writeJson(response, 200, { ok: true, ...body });
}

export function writeAdminError(
  response: ServerResponse,
  statusCode: number,
  code: string,
  message: string,
  details?: unknown
): void {
  const body: AdminErrorBody = { ok: false, code, message };
  if (details !== undefined) {
    body.details = details;
  }
  writeJson(response, statusCode, body);
}
```

- [ ] **Step 5：实现 JSON body 读取工具**

创建 `server/src/admin/adminBody.ts`：

```ts
import type { IncomingMessage } from 'node:http';

export class AdminBodyError extends Error {
  constructor(
    readonly statusCode: number,
    readonly code: string,
    message: string
  ) {
    super(message);
  }
}

export async function readAdminJsonBody<T>(
  request: IncomingMessage,
  maxBytes = 7 * 1024 * 1024
): Promise<T> {
  const chunks: Buffer[] = [];
  let total = 0;

  for await (const chunk of request) {
    const buffer = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    total += buffer.length;
    if (total > maxBytes) {
      throw new AdminBodyError(413, 'ADMIN_FILE_TOO_LARGE', '请求内容超过大小限制');
    }
    chunks.push(buffer);
  }

  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8')) as T;
  } catch {
    throw new AdminBodyError(400, 'ADMIN_BAD_REQUEST', '请求 JSON 格式不正确');
  }
}
```

- [ ] **Step 6：增加环境变量**

修改 `server/src/config/env.ts`：

```ts
ADMIN_TOKEN: z.string().min(1).default('admin-change-me'),
ADMIN_DATA_ROOT: stringFromEnv('data/admin'),
```

在 `superRefine` 中加入生产校验：

```ts
if (env.NODE_ENV === 'production' && env.ADMIN_TOKEN === 'admin-change-me') {
  context.addIssue({
    code: z.ZodIssueCode.custom,
    path: ['ADMIN_TOKEN'],
    message: 'ADMIN_TOKEN must be set to a private value in production'
  });
}
```

修改 `server/.env.example`，追加：

```text
# 后台管理：生产环境必须改成私有值。它只用于 Web 总后台，不给 App 使用。
ADMIN_TOKEN=admin-change-me

# 后台数据目录：保存最近发布结果和后台操作日志。
ADMIN_DATA_ROOT=data/admin
```

- [ ] **Step 7：运行测试和类型检查**

Run:

```powershell
npm test -- tests/admin/adminAuth.test.ts
npm run typecheck
```

Expected:

```text
PASS tests/admin/adminAuth.test.ts
```

- [ ] **Step 8：提交**

Run:

```powershell
git add server/src/config/env.ts server/.env.example server/src/admin server/tests/admin/adminAuth.test.ts
git commit -m "新增后台认证基础"
```

---

## Task 2：Server 分类配置和源文件仓库

**Files:**

- Create: `server/src/admin/records/recordSourceRepository.ts`
- Test: `server/tests/admin/recordSourceRepository.test.ts`

- [ ] **Step 1：写分类读写测试**

创建 `server/tests/admin/recordSourceRepository.test.ts`，覆盖：

```ts
import { mkdir, readFile, stat } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import {
  RecordSourceRepository,
  createCategoryId
} from '../../src/admin/records/recordSourceRepository.js';

describe('RecordSourceRepository', () => {
  test('creates a category and source directory', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    const category = await repo.createCategory({
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false
    });

    expect(category).toMatchObject({
      id: createCategoryId('中局-顺炮专题'),
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题'
    });
    await expect(stat(join(root, 'sources', '中局-顺炮专题'))).resolves.toBeTruthy();
    const config = JSON.parse(await readFile(join(root, 'categories.json'), 'utf8'));
    expect(config.categories).toHaveLength(1);
  });

  test('rejects source directory escaping sources root', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    await expect(
      repo.createCategory({
        title: '非法分类',
        sourceDir: '../escape',
        sortOrder: 10,
        accessTier: 'free',
        entitlementKey: null,
        locked: false
      })
    ).rejects.toThrow('分类目录必须位于 sources 目录内');
  });

  test('writes uploaded CBF into category source directory', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false
    });

    const uploaded = await repo.writeCbfSource(category.id, '测试棋谱.cbf', '<xml />');

    expect(uploaded.fileName).toBe('测试棋谱.cbf');
    expect(uploaded.sizeBytes).toBe(Buffer.byteLength('<xml />', 'utf8'));
    await expect(readFile(join(root, 'sources', '中局-顺炮专题', '测试棋谱.cbf'), 'utf8'))
      .resolves.toBe('<xml />');
  });
});

async function makeImportRoot(): Promise<string> {
  const root = join(tmpdir(), `admin-record-source-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  return root;
}
```

- [ ] **Step 2：运行测试确认失败**

Run:

```powershell
npm test -- tests/admin/recordSourceRepository.test.ts
```

Expected:

```text
FAIL ... Cannot find module '../../src/admin/records/recordSourceRepository.js'
```

- [ ] **Step 3：实现仓库接口**

创建 `server/src/admin/records/recordSourceRepository.ts`，导出：

```ts
import { createHash } from 'node:crypto';
import { mkdir, readFile, readdir, rm, writeFile } from 'node:fs/promises';
import { basename, isAbsolute, join, resolve, sep } from 'node:path';

import { z } from 'zod';

export interface AdminRecordCategory {
  id: string;
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
}

export interface CreateCategoryInput {
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
}

export interface UploadedSourceInfo {
  fileName: string;
  sizeBytes: number;
}

const configSchema = z.object({
  version: z.literal(1),
  categories: z.array(
    z.object({
      id: z.string().min(1),
      title: z.string().min(1),
      sourceDir: z.string().min(1),
      sortOrder: z.number().int(),
      accessTier: z.string().min(1),
      entitlementKey: z.string().min(1).nullable(),
      locked: z.boolean()
    })
  )
});

type AdminImportConfig = z.infer<typeof configSchema>;
```

实现方法：

```ts
export class RecordSourceRepository {
  constructor(private readonly importRoot: string) {}

  async listCategories(): Promise<AdminRecordCategory[]> {
    const config = await this.loadConfig();
    return [...config.categories].sort((left, right) => left.sortOrder - right.sortOrder);
  }

  async createCategory(input: CreateCategoryInput): Promise<AdminRecordCategory> {
    this.assertSourceDir(input.sourceDir);
    const config = await this.loadConfig();
    const category: AdminRecordCategory = {
      id: createCategoryId(input.title),
      ...input
    };
    if (config.categories.some((item) => item.id === category.id)) {
      throw new Error('分类 ID 已存在');
    }
    if (config.categories.some((item) => item.sourceDir === input.sourceDir)) {
      throw new Error('分类目录已存在');
    }
    const next = { version: 1 as const, categories: [...config.categories, category] };
    await mkdir(this.sourceDirPath(input.sourceDir), { recursive: true });
    await this.saveConfig(next);
    return category;
  }

  async updateCategory(
    categoryId: string,
    patch: Partial<Pick<AdminRecordCategory, 'title' | 'sortOrder' | 'accessTier' | 'entitlementKey' | 'locked'>>
  ): Promise<AdminRecordCategory> {
    const config = await this.loadConfig();
    const index = config.categories.findIndex((item) => item.id === categoryId);
    if (index < 0) throw new Error('分类不存在');
    const nextCategory = { ...config.categories[index], ...patch };
    const categories = [...config.categories];
    categories[index] = nextCategory;
    await this.saveConfig({ version: 1, categories });
    return nextCategory;
  }

  async deleteCategory(categoryId: string): Promise<void> {
    const config = await this.loadConfig();
    const category = config.categories.find((item) => item.id === categoryId);
    if (!category) throw new Error('分类不存在');
    const files = await this.listSourceFiles(categoryId);
    if (files.length > 0) throw new Error('分类下仍有棋谱，不能删除');
    await this.saveConfig({
      version: 1,
      categories: config.categories.filter((item) => item.id !== categoryId)
    });
  }

  async listSourceFiles(categoryId: string): Promise<Array<{ fileName: string; sizeBytes: number }>> {
    const category = await this.requireCategory(categoryId);
    await mkdir(this.sourceDirPath(category.sourceDir), { recursive: true });
    const entries = await readdir(this.sourceDirPath(category.sourceDir), { withFileTypes: true });
    return entries
      .filter((entry) => entry.isFile() && entry.name.toLowerCase().endsWith('.cbf'))
      .map((entry) => ({ fileName: entry.name, sizeBytes: 0 }));
  }

  async writeCbfSource(categoryId: string, fileName: string, content: string): Promise<UploadedSourceInfo> {
    if (!fileName.toLowerCase().endsWith('.cbf')) throw new Error('只允许上传 .cbf 文件');
    const safeName = basename(fileName);
    if (safeName !== fileName) throw new Error('文件名不能包含路径');
    const category = await this.requireCategory(categoryId);
    const dir = this.sourceDirPath(category.sourceDir);
    await mkdir(dir, { recursive: true });
    await writeFile(join(dir, safeName), content, 'utf8');
    return { fileName: safeName, sizeBytes: Buffer.byteLength(content, 'utf8') };
  }

  async deleteCbfSource(categoryId: string, fileName: string): Promise<void> {
    const category = await this.requireCategory(categoryId);
    await rm(join(this.sourceDirPath(category.sourceDir), basename(fileName)), { force: true });
  }

  private async loadConfig(): Promise<AdminImportConfig> {
    const path = resolve(this.importRoot, 'categories.json');
    try {
      return configSchema.parse(JSON.parse(await readFile(path, 'utf8')));
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
        return { version: 1, categories: [] };
      }
      throw error;
    }
  }

  private async saveConfig(config: AdminImportConfig): Promise<void> {
    await mkdir(this.importRoot, { recursive: true });
    await writeFile(resolve(this.importRoot, 'categories.json'), `${JSON.stringify(config, null, 2)}\n`, 'utf8');
  }

  private async requireCategory(categoryId: string): Promise<AdminRecordCategory> {
    const category = (await this.listCategories()).find((item) => item.id === categoryId);
    if (!category) throw new Error('分类不存在');
    return category;
  }

  private sourceDirPath(sourceDir: string): string {
    return resolve(this.importRoot, 'sources', sourceDir);
  }

  private assertSourceDir(sourceDir: string): void {
    const sourcesRoot = resolve(this.importRoot, 'sources');
    const sourcePath = resolve(sourcesRoot, sourceDir);
    if (
      isAbsolute(sourceDir) ||
      sourceDir.split(/[\\/]+/).includes('..') ||
      (sourcePath !== sourcesRoot && !sourcePath.startsWith(`${sourcesRoot}${sep}`))
    ) {
      throw new Error('分类目录必须位于 sources 目录内');
    }
  }
}

export function createCategoryId(title: string): string {
  const suffix = createHash('sha1').update(title).digest('hex').slice(0, 8);
  return `cat-${suffix}`;
}
```

实现时补齐 `listSourceFiles` 的真实 size 读取：对每个文件调用 `stat`。

- [ ] **Step 4：运行测试**

Run:

```powershell
npm test -- tests/admin/recordSourceRepository.test.ts
npm run typecheck
```

Expected:

```text
PASS tests/admin/recordSourceRepository.test.ts
```

- [ ] **Step 5：提交**

Run:

```powershell
git add server/src/admin/records/recordSourceRepository.ts server/tests/admin/recordSourceRepository.test.ts
git commit -m "新增后台棋谱源文件仓库"
```

---

## Task 3：Server 后台棋谱服务、发布结果和审计日志

**Files:**

- Create: `server/src/admin/adminAuditLog.ts`
- Create: `server/src/admin/overview/adminOverviewService.ts`
- Create: `server/src/admin/records/recordAdminService.ts`
- Test: `server/tests/admin/recordAdminService.test.ts`

- [ ] **Step 1：写服务测试**

创建 `server/tests/admin/recordAdminService.test.ts`，覆盖：

- 上传 Base64 CBF。
- 发布后生成 `catalog.json`。
- 最近发布结果写入 `data/admin/last-import-result.json`。
- 操作日志写入 `data/admin/audit-log.jsonl`。

核心测试片段：

```ts
const service = new RecordAdminService({
  importRoot,
  outputRoot,
  adminDataRoot,
  now: () => new Date('2026-06-14T12:00:00.000+08:00')
});

const category = await service.createCategory({
  title: '中局-顺炮专题',
  sourceDir: '中局-顺炮专题',
  sortOrder: 10,
  accessTier: 'free',
  entitlementKey: null,
  locked: false
});

await service.uploadCbf(category.id, {
  fileName: '测试棋谱.cbf',
  contentBase64: Buffer.from(validCbf, 'utf8').toString('base64')
});

const result = await service.publish();

expect(result.failureCount).toBe(0);
expect(await readFile(join(outputRoot, 'catalog.json'), 'utf8')).toContain('测试棋谱');
expect(await readFile(join(adminDataRoot, 'last-import-result.json'), 'utf8')).toContain('successCount');
expect(await readFile(join(adminDataRoot, 'audit-log.jsonl'), 'utf8')).toContain('record.publish');
```

- [ ] **Step 2：运行测试确认失败**

Run:

```powershell
npm test -- tests/admin/recordAdminService.test.ts
```

Expected:

```text
FAIL ... Cannot find module '../../src/admin/records/recordAdminService.js'
```

- [ ] **Step 3：实现审计日志**

创建 `server/src/admin/adminAuditLog.ts`：

```ts
import { mkdir, appendFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';

export interface AdminAuditEvent {
  time: string;
  action: string;
  target: string;
  ok: boolean;
  message?: string;
}

export class AdminAuditLog {
  constructor(private readonly adminDataRoot: string) {}

  async write(event: AdminAuditEvent): Promise<void> {
    const logPath = resolve(this.adminDataRoot, 'audit-log.jsonl');
    await mkdir(dirname(logPath), { recursive: true });
    await appendFile(logPath, `${JSON.stringify(event)}\n`, 'utf8');
  }
}
```

- [ ] **Step 4：实现后台棋谱服务**

创建 `server/src/admin/records/recordAdminService.ts`，职责：

```ts
export interface RecordAdminServiceOptions {
  importRoot: string;
  outputRoot: string;
  adminDataRoot: string;
  now?: () => Date;
}
```

方法：

- `listCategories()`
- `createCategory(input)`
- `updateCategory(categoryId, patch)`
- `deleteCategory(categoryId)`
- `listSources(categoryId)`
- `uploadCbf(categoryId, input)`
- `deleteSource(categoryId, fileName)`
- `publish()`

上传实现规则：

```ts
const contentBuffer = Buffer.from(input.contentBase64, 'base64');
if (contentBuffer.length > 5 * 1024 * 1024) {
  throw new Error('文件超过 5 MB 限制');
}
const content = contentBuffer.toString('utf8');
await repository.writeCbfSource(categoryId, input.fileName, content);
```

发布实现规则：

```ts
const result = await publishOnlineRecords({
  importRoot: this.importRoot,
  outputRoot: this.outputRoot,
  now: this.now()
});
await this.writeLastImportResult(result);
await this.audit.write({
  time: this.now().toISOString(),
  action: 'record.publish',
  target: 'online-records',
  ok: result.failureCount === 0,
  message: `success=${result.successCount}, failure=${result.failureCount}`
});
return result;
```

`last-import-result.json` 内容：

```json
{
  "time": "2026-06-14T12:00:00.000Z",
  "result": {
    "categoryCount": 1,
    "successCount": 2,
    "failureCount": 0,
    "failures": []
  }
}
```

- [ ] **Step 5：实现概览服务**

创建 `server/src/admin/overview/adminOverviewService.ts`：

```ts
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

import { OnlineRecordCatalog } from '../../records/onlineRecordCatalog.js';

export class AdminOverviewService {
  constructor(
    private readonly outputRoot: string,
    private readonly adminDataRoot: string
  ) {}

  async getOverview() {
    const catalog = new OnlineRecordCatalog(this.outputRoot);
    const categories = await catalog.listCategories().catch(() => []);
    const recordCount = categories.reduce((sum, category) => sum + category.recordCount, 0);
    const lastImport = await this.loadLastImport();

    return {
      categoryCount: categories.length,
      recordCount,
      lastImport
    };
  }

  private async loadLastImport(): Promise<unknown | null> {
    try {
      return JSON.parse(await readFile(resolve(this.adminDataRoot, 'last-import-result.json'), 'utf8'));
    } catch {
      return null;
    }
  }
}
```

- [ ] **Step 6：运行测试**

Run:

```powershell
npm test -- tests/admin/recordAdminService.test.ts
npm run typecheck
```

- [ ] **Step 7：提交**

Run:

```powershell
git add server/src/admin/adminAuditLog.ts server/src/admin/overview server/src/admin/records/recordAdminService.ts server/tests/admin/recordAdminService.test.ts
git commit -m "新增后台棋谱管理服务"
```

---

## Task 4：Server 后台 HTTP 路由接入

**Files:**

- Create: `server/src/admin/adminRoutes.ts`
- Create: `server/src/admin/records/recordAdminRoutes.ts`
- Modify: `server/src/index.ts`
- Test: `server/tests/http/adminRoutes.test.ts`

- [ ] **Step 1：写 HTTP 路由测试**

创建 `server/tests/http/adminRoutes.test.ts`。测试服务器结构参照 `server/tests/http/recordRoutes.test.ts`：

```ts
const handler = createAdminRequestHandler({
  adminToken: 'secret-admin',
  importRoot,
  outputRoot,
  adminDataRoot
});
server = createServer(async (request, response) => {
  if (await handler(request, response)) return;
  response.writeHead(418);
  response.end('unhandled');
});
```

覆盖：

- `GET /api/admin/me` 无 token 返回 401。
- `GET /api/admin/me` 正确 token 返回 admin。
- `POST /api/admin/records/categories` 创建分类。
- `POST /api/admin/records/categories/:id/uploads` 上传 CBF。
- `POST /api/admin/records/publish` 发布并返回结果。
- `/healthz` 不被后台 handler 消费。

- [ ] **Step 2：运行测试确认失败**

Run:

```powershell
npm test -- tests/http/adminRoutes.test.ts
```

Expected:

```text
FAIL ... Cannot find module '../../src/admin/adminRoutes.js'
```

- [ ] **Step 3：实现 `recordAdminRoutes.ts`**

创建 `server/src/admin/records/recordAdminRoutes.ts`，导出：

```ts
import type { IncomingMessage, ServerResponse } from 'node:http';

import { z } from 'zod';

import { readAdminJsonBody } from '../adminBody.js';
import { writeAdminOk } from '../adminResponse.js';
import { RecordAdminService } from './recordAdminService.js';
```

路由：

- `GET /api/admin/records/categories`
- `POST /api/admin/records/categories`
- `PATCH /api/admin/records/categories/:categoryId`
- `DELETE /api/admin/records/categories/:categoryId`
- `GET /api/admin/records/categories/:categoryId/sources`
- `POST /api/admin/records/categories/:categoryId/uploads`
- `DELETE /api/admin/records/categories/:categoryId/sources/:fileName`
- `POST /api/admin/records/publish`

请求 schema：

```ts
const createCategorySchema = z.object({
  title: z.string().min(1),
  sourceDir: z.string().min(1),
  sortOrder: z.number().int(),
  accessTier: z.string().min(1).default('free'),
  entitlementKey: z.string().min(1).nullable().default(null),
  locked: z.boolean().default(false)
});

const uploadSchema = z.object({
  fileName: z.string().min(1),
  contentBase64: z.string().min(1)
});
```

- [ ] **Step 4：实现 `adminRoutes.ts`**

创建 `server/src/admin/adminRoutes.ts`：

```ts
import type { IncomingMessage, ServerResponse } from 'node:http';

import { authenticateAdminRequest } from './adminAuth.js';
import { writeAdminError, writeAdminOk } from './adminResponse.js';
import { AdminBodyError } from './adminBody.js';
import { AdminOverviewService } from './overview/adminOverviewService.js';
import { createRecordAdminRequestHandler } from './records/recordAdminRoutes.js';

export interface AdminRequestHandlerOptions {
  adminToken: string;
  importRoot: string;
  outputRoot: string;
  adminDataRoot: string;
}
```

行为：

- 非 `/api/admin/` 返回 `false`。
- 校验 `x-admin-token`。
- `GET /api/admin/me` 返回 `{ ok: true, admin: { name: 'admin' } }`。
- `GET /api/admin/overview` 返回概览。
- 其他 `/api/admin/records/*` 交给 record admin handler。
- 捕获 `AdminBodyError`。
- 业务错误统一返回 `400 ADMIN_BAD_REQUEST`，后续可细化。

- [ ] **Step 5：接入 `server/src/index.ts`**

修改 `server/src/index.ts`：

```ts
import { createAdminRequestHandler } from './admin/adminRoutes.js';
```

初始化：

```ts
const adminHandler = createAdminRequestHandler({
  adminToken: env.ADMIN_TOKEN,
  importRoot: env.ONLINE_RECORD_IMPORT_ROOT,
  outputRoot: env.ONLINE_RECORD_ROOT,
  adminDataRoot: env.ADMIN_DATA_ROOT
});
```

HTTP server 中先处理后台：

```ts
if (await adminHandler(request, response)) {
  return;
}
```

后台和公开订阅路由互不抢路径。

- [ ] **Step 6：运行测试**

Run:

```powershell
npm test -- tests/http/adminRoutes.test.ts
npm test -- tests/http/recordRoutes.test.ts
npm run typecheck
```

- [ ] **Step 7：提交**

Run:

```powershell
git add server/src/admin/adminRoutes.ts server/src/admin/records/recordAdminRoutes.ts server/src/index.ts server/tests/http/adminRoutes.test.ts
git commit -m "接入后台管理 HTTP 路由"
```

---

## Task 5：Admin 前端项目骨架

**Files:**

- Create: `apps/admin/package.json`
- Create: `apps/admin/tsconfig.json`
- Create: `apps/admin/vite.config.ts`
- Create: `apps/admin/index.html`
- Create: `apps/admin/src/main.tsx`
- Create: `apps/admin/src/App.tsx`
- Create: `apps/admin/src/styles.css`

- [ ] **Step 1：创建 package.json**

创建 `apps/admin/package.json`：

```json
{
  "name": "pikafish-admin",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "vite --host 127.0.0.1",
    "build": "tsc -p tsconfig.json && vite build",
    "preview": "vite preview --host 127.0.0.1"
  },
  "dependencies": {
    "@vitejs/plugin-react": "^4.5.0",
    "vite": "^6.3.5",
    "typescript": "^5.7.2",
    "react": "^19.1.0",
    "react-dom": "^19.1.0"
  },
  "devDependencies": {
    "@types/react": "^19.1.0",
    "@types/react-dom": "^19.1.0"
  }
}
```

如果安装时出现 React 19 生态问题，可把 `react`、`react-dom` 和类型包降到 18，但需要同步调整 lock 文件。

- [ ] **Step 2：创建 TS/Vite 配置**

创建 `apps/admin/tsconfig.json`：

```json
{
  "compilerOptions": {
    "target": "ES2022",
    "useDefineForClassFields": true,
    "lib": ["DOM", "DOM.Iterable", "ES2022"],
    "allowJs": false,
    "skipLibCheck": true,
    "esModuleInterop": true,
    "allowSyntheticDefaultImports": true,
    "strict": true,
    "forceConsistentCasingInFileNames": true,
    "module": "ESNext",
    "moduleResolution": "Bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "noEmit": true,
    "jsx": "react-jsx"
  },
  "include": ["src"]
}
```

创建 `apps/admin/vite.config.ts`：

```ts
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  server: {
    port: 5174,
    proxy: {
      '/api': 'http://127.0.0.1:8787'
    }
  }
});
```

- [ ] **Step 3：创建 HTML 和 React 入口**

创建 `apps/admin/index.html`：

```html
<!doctype html>
<html lang="zh-CN">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Pikafish 总后台</title>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>
```

创建 `apps/admin/src/main.tsx`：

```tsx
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';

import { App } from './App';
import './styles.css';

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>
);
```

创建 `apps/admin/src/App.tsx`：

```tsx
export function App() {
  return (
    <main className="app-shell">
      <h1>Pikafish 总后台</h1>
      <p>后台项目已启动。</p>
    </main>
  );
}
```

创建 `apps/admin/src/styles.css`，使用克制后台风格：

```css
:root {
  font-family: "Microsoft YaHei", "PingFang SC", system-ui, sans-serif;
  color: #1f2933;
  background: #f4f7f6;
}

* {
  box-sizing: border-box;
}

body {
  margin: 0;
}

button,
input,
select,
textarea {
  font: inherit;
}

.app-shell {
  min-height: 100vh;
  padding: 24px;
}
```

- [ ] **Step 4：安装并构建**

Run:

```powershell
cd D:\js\pikafish_app\apps\admin
npm install
npm run build
```

Expected:

```text
vite build ...
built in ...
```

- [ ] **Step 5：提交**

Run:

```powershell
git add apps/admin
git commit -m "新增总后台前端项目骨架"
```

---

## Task 6：Admin 前端 API、登录和布局

**Files:**

- Create: `apps/admin/src/api/adminApi.ts`
- Create: `apps/admin/src/auth/adminSession.ts`
- Create: `apps/admin/src/components/AdminLayout.tsx`
- Create: `apps/admin/src/pages/LoginPage.tsx`
- Create: `apps/admin/src/pages/DashboardPage.tsx`
- Create: `apps/admin/src/pages/PlaceholderPage.tsx`
- Modify: `apps/admin/src/App.tsx`
- Modify: `apps/admin/src/styles.css`

- [ ] **Step 1：实现 session**

创建 `apps/admin/src/auth/adminSession.ts`：

```ts
const storageKey = 'pikafish.admin.token';

export function loadAdminToken(): string {
  return localStorage.getItem(storageKey) ?? '';
}

export function saveAdminToken(token: string): void {
  localStorage.setItem(storageKey, token);
}

export function clearAdminToken(): void {
  localStorage.removeItem(storageKey);
}
```

- [ ] **Step 2：实现 API client**

创建 `apps/admin/src/api/adminApi.ts`：

```ts
export interface AdminCategory {
  id: string;
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
  sourceRecordCount?: number;
  publishedRecordCount?: number;
}

export interface AdminOverview {
  categoryCount: number;
  recordCount: number;
  lastImport: unknown | null;
}

export class AdminApiError extends Error {
  constructor(
    readonly code: string,
    message: string
  ) {
    super(message);
  }
}

export class AdminApi {
  constructor(private readonly getToken: () => string) {}

  async me(): Promise<{ name: string }> {
    const body = await this.request<{ admin: { name: string } }>('/api/admin/me');
    return body.admin;
  }

  async overview(): Promise<AdminOverview> {
    const body = await this.request<{ summary: AdminOverview }>('/api/admin/overview');
    return body.summary;
  }

  private async request<T>(path: string, init: RequestInit = {}): Promise<T> {
    const response = await fetch(path, {
      ...init,
      headers: {
        'content-type': 'application/json',
        'x-admin-token': this.getToken(),
        ...init.headers
      }
    });
    const body = await response.json();
    if (!response.ok || body.ok === false) {
      throw new AdminApiError(body.code ?? 'ADMIN_REQUEST_FAILED', body.message ?? '请求失败');
    }
    return body as T;
  }
}
```

- [ ] **Step 3：实现登录页**

创建 `apps/admin/src/pages/LoginPage.tsx`：

```tsx
import { FormEvent, useState } from 'react';

import { AdminApi, AdminApiError } from '../api/adminApi';
import { saveAdminToken } from '../auth/adminSession';

export function LoginPage({ onLogin }: { onLogin: () => void }) {
  const [token, setToken] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setLoading(true);
    setError('');
    saveAdminToken(token.trim());
    try {
      await new AdminApi(() => token.trim()).me();
      onLogin();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : '登录失败');
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="login-page">
      <form className="login-panel" onSubmit={submit}>
        <h1>Pikafish 总后台</h1>
        <label>
          管理员 Token
          <input value={token} onChange={(event) => setToken(event.target.value)} />
        </label>
        {error && <p className="form-error">{error}</p>}
        <button type="submit" disabled={loading || token.trim().length === 0}>
          {loading ? '登录中' : '登录'}
        </button>
      </form>
    </main>
  );
}
```

- [ ] **Step 4：实现布局和页面路由**

创建 `AdminLayout.tsx`，用内部状态切换页面，不引入路由库：

```tsx
export type AdminPageKey = 'dashboard' | 'records' | 'keys' | 'permissions' | 'stats';

export function AdminLayout(props: {
  page: AdminPageKey;
  onPageChange: (page: AdminPageKey) => void;
  onLogout: () => void;
  children: React.ReactNode;
}) {
  const nav = [
    ['dashboard', '首页'],
    ['records', '棋谱管理'],
    ['keys', '用户 Key'],
    ['permissions', '权限设置'],
    ['stats', '数据统计']
  ] as const;

  return (
    <div className="admin-layout">
      <aside className="sidebar">
        <div className="brand">Pikafish 总后台</div>
        {nav.map(([key, label]) => (
          <button
            key={key}
            className={props.page === key ? 'active' : ''}
            onClick={() => props.onPageChange(key)}
          >
            {label}
          </button>
        ))}
        <button className="logout" onClick={props.onLogout}>退出</button>
      </aside>
      <section className="content">{props.children}</section>
    </div>
  );
}
```

创建 `DashboardPage.tsx` 和 `PlaceholderPage.tsx`。

修改 `App.tsx`：

- 初始读取 token。
- 有 token 时尝试显示后台布局。
- 无 token 时显示登录页。
- `records` 页面先显示“棋谱管理待接入”，下一任务替换。

- [ ] **Step 5：补 CSS**

在 `styles.css` 中补：

- `.login-page`
- `.login-panel`
- `.admin-layout`
- `.sidebar`
- `.content`
- `.form-error`
- `.active`

确保后台是可扫读的管理界面，不做营销页。

- [ ] **Step 6：构建**

Run:

```powershell
cd D:\js\pikafish_app\apps\admin
npm run build
```

- [ ] **Step 7：提交**

Run:

```powershell
git add apps/admin/src
git commit -m "新增总后台登录和布局"
```

---

## Task 7：Admin 前端棋谱管理页

**Files:**

- Modify: `apps/admin/src/api/adminApi.ts`
- Create: `apps/admin/src/pages/RecordsPage.tsx`
- Modify: `apps/admin/src/App.tsx`
- Modify: `apps/admin/src/styles.css`

- [ ] **Step 1：扩展 API client**

在 `AdminApi` 增加：

```ts
async listCategories(): Promise<AdminCategory[]>;
async createCategory(input: CreateCategoryInput): Promise<AdminCategory>;
async listSources(categoryId: string): Promise<AdminSourceRecord[]>;
async uploadCbf(categoryId: string, file: File): Promise<void>;
async publishRecords(): Promise<PublishResult>;
```

`uploadCbf` 使用 `FileReader` 或 `file.arrayBuffer()` 转 Base64：

```ts
const bytes = new Uint8Array(await file.arrayBuffer());
let binary = '';
for (const byte of bytes) binary += String.fromCharCode(byte);
const contentBase64 = btoa(binary);
```

- [ ] **Step 2：实现分类和棋谱列表 UI**

创建 `RecordsPage.tsx`，状态：

```ts
const [categories, setCategories] = useState<AdminCategory[]>([]);
const [selectedCategoryId, setSelectedCategoryId] = useState('');
const [sources, setSources] = useState<AdminSourceRecord[]>([]);
const [message, setMessage] = useState('');
const [error, setError] = useState('');
```

页面结构：

```text
标题：棋谱管理
左侧：分类列表 + 新建分类表单
右侧：当前分类棋谱列表 + 上传 CBF + 发布按钮 + 发布结果
```

新建分类表单字段：

- 分类名称。
- 分类目录，默认跟分类名称一样。
- 排序值。

第一轮 `accessTier` 固定 `free`，`locked` 固定 `false`，但 API 仍带字段。

- [ ] **Step 3：实现上传和发布交互**

上传：

- 未选分类时按钮 disabled。
- 仅接受 `.cbf`。
- 上传成功后刷新当前分类源文件列表。
- 显示“源文件已保存，点击发布后 App 才能看到”。

发布：

- 点击“发布线上棋谱”。
- 成功显示分类数、成功数、失败数。
- 失败显示 `failures` 列表。

- [ ] **Step 4：接入 App 页面切换**

修改 `App.tsx`：

```tsx
{page === 'records' && <RecordsPage api={api} />}
```

- [ ] **Step 5：补样式**

在 `styles.css` 中补：

- `.records-grid`
- `.category-list`
- `.data-table`
- `.toolbar`
- `.result-panel`
- `.inline-form`

注意按钮文字不能溢出，表格在小宽度下可横向滚动。

- [ ] **Step 6：构建**

Run:

```powershell
cd D:\js\pikafish_app\apps\admin
npm run build
```

- [ ] **Step 7：提交**

Run:

```powershell
git add apps/admin/src
git commit -m "新增后台棋谱管理页面"
```

---

## Task 8：部署文档、总览文档和计划清单更新

**Files:**

- Create: `docs/deployment/admin-console.md`
- Modify: `docs/project-context.md`
- Modify: `plan.md`

- [ ] **Step 1：新增后台部署文档**

创建 `docs/deployment/admin-console.md`，内容必须包含：

- 本地启动 Server：

```powershell
cd D:\js\pikafish_app\server
npm run dev
```

- 本地启动 Admin：

```powershell
cd D:\js\pikafish_app\apps\admin
npm run dev
```

- 浏览器访问：

```text
http://127.0.0.1:5174
```

- Server 环境变量：

```text
ADMIN_TOKEN=替换成私有后台密钥
ADMIN_DATA_ROOT=data/admin
```

- Nginx/Caddy 部署思路：

```text
/admin/ -> Admin 静态文件
/api/admin/ -> Node Server
/api/records/ -> Node Server
/ws -> Node Server WebSocket
```

- 上传发布验收步骤：

```text
登录后台 -> 创建分类 -> 上传 CBF -> 发布 -> App 线上订阅下载 -> 打开棋谱检查注释和分支
```

- [ ] **Step 2：更新 `docs/project-context.md`**

补充阶段 4 已进入实现，并记录：

- `apps/admin` 项目。
- `server/src/admin` 模块。
- 后台本地启动命令。
- `ADMIN_TOKEN` 和 `ADMIN_DATA_ROOT`。

- [ ] **Step 3：更新 `plan.md`**

用 UTF-8 打开并保存。把阶段 4 细分为：

```markdown
- ✅ 阶段 4 设计：Web 总后台设计文档
- ❌ 阶段 4.1：后台管理 API
- ❌ 阶段 4.2：后台前端骨架
- ❌ 阶段 4.3：棋谱分类、上传、发布闭环
- ❌ 阶段 4.4：用户 Key 管理
- ❌ 阶段 4.5：权限和购买状态
- ❌ 阶段 4.6：后台数据统计
```

如果 `plan.md` 仍有历史乱码，先整体重写为 UTF-8 中文清单，保留已完成/未完成信息。

- [ ] **Step 4：提交**

Run:

```powershell
git add docs/deployment/admin-console.md docs/project-context.md plan.md
git commit -m "更新总后台文档和计划清单"
```

---

## Task 9：全量验证和本地验收

**Files:**

- No source changes expected.

- [ ] **Step 1：Server 全量检查**

Run:

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
npm run build
```

Expected:

```text
TypeScript 无错误
Vitest 全部通过
dist 构建成功
```

- [ ] **Step 2：Admin 构建检查**

Run:

```powershell
cd D:\js\pikafish_app\apps\admin
npm run build
```

Expected:

```text
TypeScript 无错误
Vite build 成功
```

- [ ] **Step 3：App 棋谱相关回归**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record
```

Expected:

```text
All tests passed
```

- [ ] **Step 4：手动联调**

启动 Server：

```powershell
cd D:\js\pikafish_app\server
$env:ADMIN_TOKEN="secret-admin"
npm run dev
```

启动 Admin：

```powershell
cd D:\js\pikafish_app\apps\admin
npm run dev
```

打开：

```text
http://127.0.0.1:5174
```

手测：

1. 输入 `secret-admin` 登录。
2. 创建分类。
3. 上传 `.cbf`。
4. 点击发布。
5. 确认 `server/data/online-records/catalog.json` 更新。
6. 启动 App 或使用已有 App，打开线上订阅。
7. 下载刚发布的棋谱。
8. 打开棋谱，确认标题、招法、分支、注释正常。

- [ ] **Step 5：编码和工作区检查**

Run:

```powershell
cd D:\js\pikafish_app
rg -n "\x{FFFD}" .
git status --short
```

Expected:

```text
无乱码替换字符
工作区只剩预期文件，或完全干净
```

- [ ] **Step 6：最终提交或确认已分任务提交**

如果前面每个 Task 已单独提交，这一步只需确认：

```powershell
git log --oneline -8
```

如果还有未提交文档或小修正：

```powershell
git add <files>
git commit -m "完成阶段4总后台第一轮"
```

---

## 第一轮验收清单

阶段 4 第一轮完成时，必须满足：

- [ ] `GET /api/admin/me` 可用，并且需要 `x-admin-token`。
- [ ] 后台错误 Token 无法访问。
- [ ] 后台可以创建一级分类。
- [ ] 后台可以上传 `.cbf`。
- [ ] 后台可以发布线上棋谱。
- [ ] 发布失败时旧 `catalog.json` 不被破坏。
- [ ] App 线上订阅能看到后台发布的棋谱。
- [ ] App 下载后能打开棋谱，分支和注释正常。
- [ ] `npm run typecheck` 通过。
- [ ] `npm test` 通过。
- [ ] `apps/admin npm run build` 通过。
- [ ] `flutter test test/game_record` 通过。
- [ ] 文档说明本地启动和部署方式。

## 执行建议

推荐使用 Subagent-Driven：

1. 每个 Task 派一个独立 subagent 实现。
2. 每个 Task 完成后主会话做 review。
3. 通过测试后提交。
4. 再进入下一个 Task。

这样可以避免一个会话同时塞下 Server、Admin 前端、文档和联调细节，后面排查问题也更清楚。
