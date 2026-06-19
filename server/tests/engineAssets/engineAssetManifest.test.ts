import { mkdir, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { describe, expect, test } from "vitest";

import {
  EngineAssetManifestError,
  loadEngineAssetManifest,
} from "../../src/engineAssets/engineAssetManifest.js";

describe("engine asset manifest", () => {
  test("loads a valid manifest and finds assets by id", async () => {
    const root = await makeManifestRoot({
      assets: [
        makeAsset({
          id: "pikafish-nnue-arm64",
          abi: "arm64-v8a",
          fileName: "pikafish-arm64.nnue",
        }),
        makeAsset({
          id: "pikafish-nnue-x86",
          abi: "x86_64",
          fileName: "pikafish-x86.nnue",
        }),
      ],
    });

    const manifest = await loadEngineAssetManifest(root);

    expect(manifest.version).toBe(1);
    expect(manifest.findAsset("pikafish-nnue-arm64")).toMatchObject({
      id: "pikafish-nnue-arm64",
      abi: "arm64-v8a",
      fileName: "pikafish-arm64.nnue",
    });
    expect(manifest.findAsset("missing")).toBeNull();
    expect(manifest.toJson().assets).toHaveLength(2);
  });

  test("rejects duplicate asset ids", async () => {
    const root = await makeManifestRoot({
      assets: [
        makeAsset({ id: "duplicated", fileName: "first.nnue" }),
        makeAsset({ id: "duplicated", fileName: "second.nnue" }),
      ],
    });

    await expect(loadEngineAssetManifest(root)).rejects.toEqual(
      new EngineAssetManifestError(
        "duplicate_asset_id",
        "Duplicate engine asset id: duplicated",
      ),
    );
  });

  test("rejects file names with control characters", async () => {
    const root = await makeManifestRoot({
      assets: [makeAsset({ fileName: "bad\r\n.nnue" })],
    });

    await expect(loadEngineAssetManifest(root)).rejects.toEqual(
      new EngineAssetManifestError(
        "manifest_invalid",
        "Engine asset manifest is invalid",
      ),
    );
  });
});

async function makeManifestRoot(value: { assets: unknown[] }): Promise<string> {
  const root = join(tmpdir(), `engine-assets-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  await writeFile(
    join(root, "manifest.json"),
    `${JSON.stringify(
      {
        version: 1,
        updatedAt: "2026-06-17T12:00:00.000+08:00",
        ...value,
      },
      null,
      2,
    )}\n`,
    "utf8",
  );
  return root;
}

function makeAsset(overrides: Partial<ReturnType<typeof baseAsset>> = {}) {
  return {
    ...baseAsset(),
    ...overrides,
  };
}

function baseAsset() {
  return {
    id: "pikafish-nnue-arm64",
    type: "nnue",
    platform: "android",
    abi: "arm64-v8a",
    engineVersion: "2026-06-17",
    fileName: "pikafish.nnue",
    sizeBytes: 123456,
    sha256: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
    downloadUrl: "https://example.test/downloads/pikafish.nnue",
    minAppVersion: "1.0.0",
    requiredEntitlement: null,
  };
}
