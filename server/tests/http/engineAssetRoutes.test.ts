import { mkdir, writeFile } from "node:fs/promises";
import { createServer, type Server } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { afterEach, beforeEach, describe, expect, test } from "vitest";

import { AccessKeyRepository } from "../../src/auth/accessKeyRepository.js";
import { AccessKeyService } from "../../src/auth/accessKeyService.js";
import { EngineAssetRepository } from "../../src/engineAssets/engineAssetRepository.js";
import { createEngineAssetRequestHandler } from "../../src/http/engineAssetRoutes.js";

describe("engine asset HTTP routes", () => {
  let server: Server;
  let baseUrl: string;

  beforeEach(async () => {
    const root = await makeAssetRoot();
    const accessKeyService = new AccessKeyService({
      repository: new AccessKeyRepository(await makeAccessKeyRoot()),
    });
    const engineAssetHandler = createEngineAssetRequestHandler({
      legacyAccessKey: "secret-key",
      accessKeyService,
      repository: new EngineAssetRepository(root),
    });
    server = createServer(async (request, response) => {
      if (await engineAssetHandler(request, response)) {
        return;
      }

      response.writeHead(418, { "content-type": "text/plain; charset=utf-8" });
      response.end("unhandled");
    });
    baseUrl = await listen(server);
  });

  afterEach(async () => {
    await closeServer(server);
  });

  test("serves the manifest when the access key is valid", async () => {
    const response = await fetch(`${baseUrl}/api/engine-assets/manifest`, {
      headers: { "x-access-key": "secret-key" },
    });
    const body = await response.json();

    expect(response.status).toBe(200);
    expect(body).toMatchObject({
      ok: true,
      manifest: {
        version: 1,
        assets: [
          {
            id: "pikafish-nnue-arm64",
            abi: "arm64-v8a",
            fileName: "pikafish.nnue",
          },
        ],
      },
    });
  });

  test("serves engine asset downloads as octet-stream bytes", async () => {
    const response = await fetch(
      `${baseUrl}/api/engine-assets/pikafish-nnue-arm64/download`,
      {
        headers: { "x-access-key": "secret-key", connection: "close" },
      },
    );
    const body = new Uint8Array(await response.arrayBuffer());

    expect(response.status).toBe(200);
    expect(response.headers.get("content-type")).toContain(
      "application/octet-stream",
    );
    expect(response.headers.get("content-length")).toBe("5");
    expect(response.headers.get("content-disposition")).toBe(
      `attachment; filename="pikafish.nnue"; filename*=UTF-8''${encodeURIComponent(
        "pikafish.nnue",
      )}`,
    );
    expect([...body]).toEqual([0, 1, 2, 3, 255]);
  });

  test("serves downloads with non-ASCII filenames using encoded content disposition", async () => {
    await closeServer(server);
    const root = await makeAssetRoot({ fileName: "测试.nnue" });
    const accessKeyService = new AccessKeyService({
      repository: new AccessKeyRepository(await makeAccessKeyRoot()),
    });
    const engineAssetHandler = createEngineAssetRequestHandler({
      legacyAccessKey: "secret-key",
      accessKeyService,
      repository: new EngineAssetRepository(root),
    });
    server = createServer(async (request, response) => {
      if (await engineAssetHandler(request, response)) {
        return;
      }

      response.writeHead(418, { "content-type": "text/plain; charset=utf-8" });
      response.end("unhandled");
    });
    baseUrl = await listen(server);

    const response = await fetch(
      `${baseUrl}/api/engine-assets/pikafish-nnue-arm64/download`,
      {
        headers: { "x-access-key": "secret-key", connection: "close" },
      },
    );
    await response.arrayBuffer();

    expect(response.status).toBe(200);
    const contentDisposition =
      response.headers.get("content-disposition") ?? "";
    expect(contentDisposition).toContain("filename*=");
    expect(contentDisposition).toContain(
      `filename*=UTF-8''${encodeURIComponent("测试.nnue")}`,
    );
  });

  test("requires the access key", async () => {
    const response = await fetch(`${baseUrl}/api/engine-assets/manifest`);

    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({
      ok: false,
      code: "KEY_MISSING",
      message: "用户 Key 不能为空",
    });
  });

  test("checks the access key before the method", async () => {
    const unauthorizedPostResponse = await fetch(
      `${baseUrl}/api/engine-assets/manifest`,
      {
        method: "POST",
      },
    );

    expect(unauthorizedPostResponse.status).toBe(401);
    expect(await unauthorizedPostResponse.json()).toEqual({
      ok: false,
      code: "KEY_MISSING",
      message: "用户 Key 不能为空",
    });

    const authorizedPostResponse = await fetch(
      `${baseUrl}/api/engine-assets/manifest`,
      {
        method: "POST",
        headers: { "x-access-key": "secret-key" },
      },
    );

    expect(authorizedPostResponse.status).toBe(405);
    expect(await authorizedPostResponse.json()).toMatchObject({
      ok: false,
      code: "method_not_allowed",
    });
  });

  test("maps missing assets to asset_not_found", async () => {
    const response = await fetch(
      `${baseUrl}/api/engine-assets/missing/download`,
      {
        headers: { "x-access-key": "secret-key" },
      },
    );

    expect(response.status).toBe(404);
    expect(await response.json()).toMatchObject({
      ok: false,
      code: "asset_not_found",
    });
  });

  test("maps invalid percent-encoded asset ids to invalid_asset_id", async () => {
    const response = await fetch(
      `${baseUrl}/api/engine-assets/%E0%A4%A/download`,
      {
        headers: { "x-access-key": "secret-key" },
      },
    );

    expect(response.status).toBe(400);
    expect(await response.json()).toEqual({
      ok: false,
      code: "invalid_asset_id",
      message: "Invalid asset id",
    });
  });

  test("does not consume unrelated routes", async () => {
    const response = await fetch(`${baseUrl}/healthz`, {
      headers: { "x-access-key": "secret-key" },
    });

    expect(response.status).toBe(418);
    expect(await response.text()).toBe("unhandled");
  });
});

async function makeAssetRoot(
  options: { fileName?: string } = {},
): Promise<string> {
  const fileName = options.fileName ?? "pikafish.nnue";
  const root = join(
    tmpdir(),
    `engine-asset-routes-${Date.now()}-${Math.random()}`,
  );
  await mkdir(join(root, "arm64-v8a"), { recursive: true });
  await writeFile(
    join(root, "manifest.json"),
    `${JSON.stringify(
      {
        version: 1,
        updatedAt: "2026-06-17T12:00:00.000+08:00",
        assets: [
          {
            id: "pikafish-nnue-arm64",
            type: "nnue",
            platform: "android",
            abi: "arm64-v8a",
            engineVersion: "2026-06-17",
            fileName,
            sizeBytes: 5,
            sha256:
              "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
            downloadUrl: "https://example.test/downloads/pikafish.nnue",
            minAppVersion: "1.0.0",
            requiredEntitlement: null,
          },
        ],
      },
      null,
      2,
    )}\n`,
    "utf8",
  );
  await writeFile(
    join(root, "arm64-v8a", fileName),
    Buffer.from([0, 1, 2, 3, 255]),
  );
  return root;
}

async function makeAccessKeyRoot(): Promise<string> {
  const root = join(
    tmpdir(),
    `engine-asset-access-${Date.now()}-${Math.random()}`,
  );
  await mkdir(root, { recursive: true });
  return root;
}

async function listen(server: Server): Promise<string> {
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  const address = server.address();

  if (address === null || typeof address === "string") {
    throw new Error("Expected HTTP server to listen on a TCP port");
  }

  return `http://127.0.0.1:${address.port}`;
}

async function closeServer(server: Server): Promise<void> {
  if (!server.listening) {
    return;
  }

  await new Promise<void>((resolve, reject) => {
    server.close((error) => {
      if (error) reject(error);
      else resolve();
    });
  });
}
