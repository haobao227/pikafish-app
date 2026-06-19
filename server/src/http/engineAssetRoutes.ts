import type { IncomingMessage, ServerResponse } from "node:http";
import type { ReadStream } from "node:fs";

import type { AccessKeyService } from "../auth/accessKeyService.js";
import { authenticateRequest } from "../auth/requestAuth.js";
import {
  type EngineAssetRepository,
  EngineAssetRepositoryError,
} from "../engineAssets/engineAssetRepository.js";
import { writeJson } from "./httpResponse.js";

export interface EngineAssetRouteOptions {
  legacyAccessKey: string;
  accessKeyService: Pick<AccessKeyService, "legacyIdentity" | "validateSecret" | "hasEntitlement">;
  repository: EngineAssetRepository;
}

export function createEngineAssetRequestHandler(
  options: EngineAssetRouteOptions,
) {
  return async (
    request: IncomingMessage,
    response: ServerResponse,
  ): Promise<boolean> => {
    const url = new URL(request.url ?? "/", "http://localhost");
    if (!url.pathname.startsWith("/api/engine-assets/")) {
      return false;
    }

    const auth = await authenticateRequest({
      headers: request.headers,
      legacyAccessKey: options.legacyAccessKey,
      accessKeyService: options.accessKeyService,
    });
    if (!auth.ok) {
      writeJson(response, auth.statusCode, {
        ok: false,
        code: auth.code,
        message: auth.message,
      });
      return true;
    }

    if (request.method !== "GET") {
      writeJson(response, 405, {
        ok: false,
        code: "method_not_allowed",
        message: "Method not allowed",
      });
      return true;
    }

    try {
      if (url.pathname === "/api/engine-assets/manifest") {
        const manifest = await options.repository.getManifest();
        writeJson(response, 200, { ok: true, manifest: manifest.toJson() });
        return true;
      }

      const downloadMatch = url.pathname.match(
        /^\/api\/engine-assets\/([^/]+)\/download$/,
      );
      if (downloadMatch) {
        const assetId = decodeAssetId(downloadMatch[1]);
        if (assetId === null) {
          writeJson(response, 400, {
            ok: false,
            code: "invalid_asset_id",
            message: "Invalid asset id",
          });
          return true;
        }

        const download = await options.repository.getDownload(assetId);
        if (
          !options.accessKeyService.hasEntitlement(
            auth.identity,
            download.asset.requiredEntitlement,
          )
        ) {
          writeJson(response, 403, {
            ok: false,
            code: "ENTITLEMENT_REQUIRED",
            message: "当前用户 Key 没有下载这份引擎资源的权限",
          });
          return true;
        }

        response.writeHead(200, {
          "content-type": "application/octet-stream",
          "content-length": String(download.sizeBytes),
          "content-disposition": createContentDisposition(
            download.asset.fileName,
          ),
        });
        await pipeAssetToResponse(download.stream, response);
        return true;
      }

      writeJson(response, 404, {
        ok: false,
        code: "not_found",
        message: "Not found",
      });
      return true;
    } catch (error) {
      if (error instanceof EngineAssetRepositoryError) {
        writeJson(response, 404, {
          ok: false,
          code: error.code,
          message: error.message,
        });
        return true;
      }

      if (response.headersSent) {
        response.destroy(error instanceof Error ? error : undefined);
        return true;
      }

      writeJson(response, 500, {
        ok: false,
        code: "engine_asset_error",
        message: "Engine asset error",
      });
      return true;
    }
  };
}

function escapeHeaderQuotedString(value: string): string {
  return value.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
}

function createContentDisposition(fileName: string): string {
  const fallbackFileName =
    fileName.replace(/[^A-Za-z0-9._-]/g, "_") || "download.nnue";
  return `attachment; filename="${escapeHeaderQuotedString(
    fallbackFileName,
  )}"; filename*=UTF-8''${encodeURIComponent(fileName)}`;
}

function pipeAssetToResponse(
  stream: ReadStream,
  response: ServerResponse,
): Promise<void> {
  return new Promise((resolve, reject) => {
    const cleanup = () => {
      stream.off("error", onError);
      response.off("error", onError);
      response.off("finish", onFinish);
    };
    const onError = (error: Error) => {
      cleanup();
      reject(error);
    };
    const onFinish = () => {
      cleanup();
      resolve();
    };

    stream.on("error", onError);
    response.on("error", onError);
    response.on("finish", onFinish);
    stream.pipe(response);
  });
}

function decodeAssetId(value: string): string | null {
  try {
    const decoded = decodeURIComponent(value);
    return /^[A-Za-z0-9._-]+$/.test(decoded) ? decoded : null;
  } catch (error) {
    if (error instanceof URIError) {
      return null;
    }
    throw error;
  }
}
