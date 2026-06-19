import { readFile } from "node:fs/promises";
import { join } from "node:path";

import { z } from "zod";

const assetIdSchema = z.string().regex(/^[A-Za-z0-9._-]+$/);

const engineAssetSchema = z.object({
  id: assetIdSchema,
  type: z.literal("nnue"),
  platform: z.literal("android"),
  abi: z.union([z.literal("arm64-v8a"), z.literal("x86_64")]),
  engineVersion: z.string().min(1),
  fileName: z
    .string()
    .min(1)
    .refine(
      (value) =>
        !value.includes("/") &&
        !value.includes("\\") &&
        !/[\u0000-\u001f\u007f]/.test(value),
    ),
  sizeBytes: z.number().int().nonnegative(),
  sha256: z.string().regex(/^[0-9a-f]{64}$/),
  downloadUrl: z.string().min(1),
  minAppVersion: z.string().min(1),
  requiredEntitlement: z.string().min(1).nullable(),
});

const engineAssetManifestDtoSchema = z.object({
  version: z.literal(1),
  updatedAt: z.string(),
  assets: z.array(engineAssetSchema),
});

export type EngineAsset = z.infer<typeof engineAssetSchema>;
export type EngineAssetManifestDto = z.infer<
  typeof engineAssetManifestDtoSchema
>;

export type EngineAssetManifestErrorCode =
  | "manifest_not_found"
  | "manifest_invalid"
  | "duplicate_asset_id";

export class EngineAssetManifestError extends Error {
  constructor(
    public readonly code: EngineAssetManifestErrorCode,
    message: string,
  ) {
    super(message);
    this.name = "EngineAssetManifestError";
  }
}

export class EngineAssetManifest {
  private readonly assetsById = new Map<string, EngineAsset>();

  constructor(private readonly dto: EngineAssetManifestDto) {
    for (const asset of dto.assets) {
      if (this.assetsById.has(asset.id)) {
        throw new EngineAssetManifestError(
          "duplicate_asset_id",
          `Duplicate engine asset id: ${asset.id}`,
        );
      }
      this.assetsById.set(asset.id, asset);
    }
  }

  get version(): 1 {
    return this.dto.version;
  }

  toJson(): EngineAssetManifestDto {
    return this.dto;
  }

  findAsset(assetId: string): EngineAsset | null {
    return this.assetsById.get(assetId) ?? null;
  }
}

export async function loadEngineAssetManifest(
  root: string,
): Promise<EngineAssetManifest> {
  let raw: string;
  try {
    raw = await readFile(join(root, "manifest.json"), "utf8");
  } catch (error) {
    if (isNodeError(error) && error.code === "ENOENT") {
      throw new EngineAssetManifestError(
        "manifest_not_found",
        "Engine asset manifest not found",
      );
    }
    throw error;
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new EngineAssetManifestError(
      "manifest_invalid",
      "Engine asset manifest is invalid",
    );
  }

  const result = engineAssetManifestDtoSchema.safeParse(parsed);
  if (!result.success) {
    throw new EngineAssetManifestError(
      "manifest_invalid",
      "Engine asset manifest is invalid",
    );
  }

  return new EngineAssetManifest(result.data);
}

function isNodeError(error: unknown): error is NodeJS.ErrnoException {
  return error instanceof Error && "code" in error;
}
