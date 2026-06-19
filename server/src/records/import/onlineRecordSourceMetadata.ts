import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { basename, resolve } from 'node:path';

import { z } from 'zod';

export interface SourceRecordMetadata {
  title: string | null;
  sortOrder: number;
  published: boolean;
}

export interface SourceRecordMetadataFile {
  version: 1;
  records: Record<string, SourceRecordMetadata>;
}

const metadataSchema = z.object({
  version: z.literal(1),
  records: z.record(
    z.object({
      title: z.string().min(1).nullable(),
      sortOrder: z.number().int(),
      published: z.boolean()
    })
  )
});

export async function loadSourceRecordMetadata(
  root: string
): Promise<SourceRecordMetadataFile> {
  try {
    return metadataSchema.parse(
      JSON.parse(await readFile(resolve(root, 'source-records.json'), 'utf8'))
    );
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
      return { version: 1, records: {} };
    }
    throw error;
  }
}

export async function saveSourceRecordMetadata(
  root: string,
  metadata: SourceRecordMetadataFile
): Promise<void> {
  await mkdir(root, { recursive: true });
  await writeFile(
    resolve(root, 'source-records.json'),
    `${JSON.stringify(metadataSchema.parse(metadata), null, 2)}\n`,
    'utf8'
  );
}

export function sourceRecordKey(sourceDir: string, fileName: string): string {
  return `${normalizeSourcePath(sourceDir)}/${normalizeSourcePath(fileName)}`;
}

export function defaultSourceRecordMetadata({
  fileName,
  sortOrder
}: {
  fileName: string;
  sortOrder: number;
}): SourceRecordMetadata {
  return {
    title: basename(fileName).replace(/\.cbf$/i, ''),
    sortOrder,
    published: true
  };
}

export function normalizeSourcePath(value: string): string {
  return value
    .split(/[\\/]+/)
    .filter((part) => part.length > 0)
    .join('/');
}
