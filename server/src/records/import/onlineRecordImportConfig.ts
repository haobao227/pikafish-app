import { readFile } from 'node:fs/promises';
import { isAbsolute, resolve, sep } from 'node:path';

import { z } from 'zod';

const importCategorySchema = z.object({
  id: z.string().min(1),
  title: z.string().min(1),
  sourceDir: z.string().min(1),
  sortOrder: z.number().int(),
  accessTier: z.string().min(1),
  entitlementKey: z.string().min(1).nullable(),
  locked: z.boolean(),
  published: z.boolean().default(true)
});

const importConfigSchema = z.object({
  version: z.literal(1),
  categories: z.array(importCategorySchema)
});

export type OnlineRecordImportCategory = z.infer<typeof importCategorySchema>;
export type OnlineRecordImportConfig = z.infer<typeof importConfigSchema>;

export async function loadOnlineRecordImportConfig(
  root: string
): Promise<OnlineRecordImportConfig> {
  const raw = await readFile(resolve(root, 'categories.json'), 'utf8');
  const config = importConfigSchema.parse(JSON.parse(raw));
  validateImportConfig(config, root);

  return {
    ...config,
    categories: config.categories
      .filter((category) => category.published)
      .sort((left, right) => left.sortOrder - right.sortOrder)
  };
}

function validateImportConfig(config: OnlineRecordImportConfig, root: string): void {
  const categoryIds = new Set<string>();
  const sourcesRoot = resolve(root, 'sources');

  for (const category of config.categories) {
    if (categoryIds.has(category.id)) {
      throw new Error(`Duplicate import category id: ${category.id}`);
    }
    categoryIds.add(category.id);

    assertSourceDirInsideSourcesRoot(sourcesRoot, category.sourceDir);
  }
}

function assertSourceDirInsideSourcesRoot(sourcesRoot: string, sourceDir: string): void {
  const sourcePath = resolve(sourcesRoot, sourceDir);
  if (
    isAbsolute(sourceDir) ||
    sourceDir.split(/[\\/]+/).includes('..') ||
    (sourcePath !== sourcesRoot && !sourcePath.startsWith(`${sourcesRoot}${sep}`))
  ) {
    throw new Error('Import category sourceDir must stay inside sources root');
  }
}
