import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import { isAbsolute, relative, resolve } from 'node:path';

import type { ReadStream } from 'node:fs';

import {
  type EngineAsset,
  type EngineAssetManifest,
  loadEngineAssetManifest
} from './engineAssetManifest.js';

export interface EngineAssetDownload {
  asset: EngineAsset;
  filePath: string;
  sizeBytes: number;
  stream: ReadStream;
}

export type EngineAssetRepositoryErrorCode = 'asset_not_found' | 'asset_file_not_found';

export class EngineAssetRepositoryError extends Error {
  constructor(
    public readonly code: EngineAssetRepositoryErrorCode,
    message: string
  ) {
    super(message);
    this.name = 'EngineAssetRepositoryError';
  }
}

export class EngineAssetRepository {
  constructor(private readonly root: string) {}

  async getManifest(): Promise<EngineAssetManifest> {
    return loadEngineAssetManifest(this.root);
  }

  async getDownload(assetId: string): Promise<EngineAssetDownload> {
    const manifest = await this.getManifest();
    const asset = manifest.findAsset(assetId);
    if (!asset) {
      throw new EngineAssetRepositoryError('asset_not_found', 'Engine asset not found');
    }

    const filePath = this.resolveAssetFilePath(asset);
    let fileStat;
    try {
      fileStat = await stat(filePath);
    } catch (error) {
      if (isNodeError(error) && error.code === 'ENOENT') {
        throw new EngineAssetRepositoryError(
          'asset_file_not_found',
          'Engine asset file not found'
        );
      }
      throw error;
    }

    if (!fileStat.isFile()) {
      throw new EngineAssetRepositoryError('asset_file_not_found', 'Engine asset file not found');
    }

    return {
      asset,
      filePath,
      sizeBytes: fileStat.size,
      stream: createReadStream(filePath)
    };
  }

  private resolveAssetFilePath(asset: EngineAsset): string {
    const rootPath = resolve(this.root);
    const filePath = resolve(rootPath, asset.abi, asset.fileName);
    const relativePath = relative(rootPath, filePath);

    if (relativePath.startsWith('..') || isAbsolute(relativePath)) {
      throw new EngineAssetRepositoryError('asset_file_not_found', 'Engine asset file not found');
    }

    return filePath;
  }
}

function isNodeError(error: unknown): error is NodeJS.ErrnoException {
  return error instanceof Error && 'code' in error;
}
