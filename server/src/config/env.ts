import { z } from 'zod';

const integerFromEnv = (defaultValue: number) =>
  z
    .preprocess((value) => {
      if (value === undefined || value === '') {
        return defaultValue;
      }

      return Number(value);
    }, z.number().int().positive());

const envSchema = z.object({
  PORT: integerFromEnv(8787),
  ACCESS_KEY: z.string().min(1).default('change-me'),
  PIKAFISH_BIN: z.string().min(1).default('/opt/pikafish/pikafish-avx2'),
  PIKAFISH_WORKDIR: z.string().min(1).default('/opt/pikafish'),
  PIKAFISH_EVALFILE: z.string().min(1).default('/opt/pikafish/pikafish.nnue'),
  ENGINE_THREADS: integerFromEnv(1),
  ENGINE_HASH_MB: integerFromEnv(64),
  ANALYSIS_UPDATE_MS: integerFromEnv(300),
  ANALYSIS_MAX_MS: integerFromEnv(60000),
  ANALYSIS_IDLE_MS: integerFromEnv(120000)
});

export type AppEnv = z.infer<typeof envSchema>;

export function loadEnv(env: NodeJS.ProcessEnv = process.env): AppEnv {
  return envSchema.parse(env);
}
