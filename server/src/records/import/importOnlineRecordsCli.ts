import 'dotenv/config';

import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

import { loadEnv } from '../../config/env.js';
import { publishOnlineRecords } from './onlineRecordPublisher.js';

export interface RunImportOnlineRecordsCliOptions {
  env?: NodeJS.ProcessEnv;
  now?: Date;
  writeLine?: (message: string) => void;
  writeError?: (message: string) => void;
}

export async function runImportOnlineRecordsCli(
  options: RunImportOnlineRecordsCliOptions = {}
): Promise<number> {
  const writeLine = options.writeLine ?? console.log;
  const writeError = options.writeError ?? console.error;

  try {
    const env = loadEnv(options.env ?? process.env);
    const result = await publishOnlineRecords({
      importRoot: resolve(env.ONLINE_RECORD_IMPORT_ROOT),
      outputRoot: resolve(env.ONLINE_RECORD_ROOT),
      now: options.now ?? new Date()
    });

    writeLine('线上棋谱导入完成');
    writeLine(`分类: ${result.categoryCount}`);
    writeLine(`成功: ${result.successCount}`);
    writeLine(`失败: ${result.failureCount}`);

    if (result.failures.length > 0) {
      writeError('失败列表:');
      for (const failure of result.failures) {
        writeError(`- ${failure.sourcePath}: ${failure.message}`);
      }
    }

    return result.failureCount === 0 ? 0 : 1;
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    writeError(`线上棋谱导入失败: ${message}`);
    return 1;
  }
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  runImportOnlineRecordsCli().then((code) => {
    process.exitCode = code;
  });
}
