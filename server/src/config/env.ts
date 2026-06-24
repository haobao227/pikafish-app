import { z } from 'zod';

const integerFromEnv = (defaultValue: number, schema = z.number().int().positive()) =>
  z
    .preprocess((value) => {
      if (value === undefined || value === '') {
        return defaultValue;
      }

      return Number(value);
    }, schema);

const optionalStringFromEnv = () =>
  z.preprocess((value) => (value === '' ? undefined : value), z.string().min(1).optional());

const stringFromEnv = (defaultValue: string) =>
  z.preprocess(
    (value) => {
      if (value === undefined || value === '') {
        return defaultValue;
      }

      return value;
    },
    z.string().min(1)
  );

const envSchema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
    HOST: optionalStringFromEnv(),
    PORT: integerFromEnv(8787, z.number().int().min(1).max(65535)),
    ACCESS_KEY: z.string().min(1).default('change-me'),
    ADMIN_TOKEN: z.string().min(1).default('admin-change-me'),
    ADMIN_DATA_ROOT: stringFromEnv('data/admin'),
    PIKAFISH_BIN: z.string().min(1).default('/opt/pikafish/pikafish-avx2'),
    PIKAFISH_WORKDIR: z.string().min(1).default('/opt/pikafish'),
    PIKAFISH_EVALFILE: z.string().min(1).default('/opt/pikafish/pikafish.nnue'),
    ENGINE_THREADS: integerFromEnv(1),
    ENGINE_HASH_MB: integerFromEnv(64),
    ANALYSIS_UPDATE_MS: integerFromEnv(300),
    ANALYSIS_MAX_MS: integerFromEnv(60000),
    ANALYSIS_IDLE_MS: integerFromEnv(120000),
    MAX_WS_CONNECTIONS: integerFromEnv(32),
    WS_RATE_LIMIT_MAX_MESSAGES: integerFromEnv(120),
    WS_RATE_LIMIT_WINDOW_MS: integerFromEnv(10000),
    MAX_ENGINE_PROCESSES: integerFromEnv(3),
    MAX_ENGINE_QUEUE: integerFromEnv(20, z.number().int().min(0)),
    ENGINE_QUEUE_TIMEOUT_MS: integerFromEnv(15000),
    ALERT_ACTIVE_CONNECTIONS_WARN: integerFromEnv(30, z.number().int().min(0)),
    ALERT_ENGINE_ACTIVE_WARN: integerFromEnv(3, z.number().int().min(0)),
    ALERT_ENGINE_QUEUE_WARN: integerFromEnv(5, z.number().int().min(0)),
    ALERT_ENGINE_REJECTED_WARN: integerFromEnv(1, z.number().int().min(0)),
    ALERT_STATE_FILE: stringFromEnv('logs/alert-state.json'),
    ONLINE_RECORD_IMPORT_ROOT: stringFromEnv('data/online-record-import'),
    ONLINE_RECORD_ROOT: stringFromEnv('data/online-records'),
    ENGINE_ASSET_ROOT: stringFromEnv('data/engine-assets'),
    APP_RELEASE_ROOT: stringFromEnv('data/app-release'),
    SERVER_BASE_URL: optionalStringFromEnv(),
    PROBE_TIMEOUT_MS: integerFromEnv(5000)
  })
  .superRefine((env, context) => {
    if (env.NODE_ENV === 'production' && env.ACCESS_KEY === 'change-me') {
      context.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['ACCESS_KEY'],
        message: 'ACCESS_KEY must be set to a private value in production'
      });
    }

    if (env.NODE_ENV === 'production' && env.ADMIN_TOKEN === 'admin-change-me') {
      context.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['ADMIN_TOKEN'],
        message: 'ADMIN_TOKEN must be set to a private value in production'
      });
    }
  });

type LoadedAppEnv = z.infer<typeof envSchema>;

export type AppEnv = Omit<LoadedAppEnv, 'ENGINE_ASSET_ROOT' | 'APP_RELEASE_ROOT'> & {
  ENGINE_ASSET_ROOT?: string;
  APP_RELEASE_ROOT?: string;
};

export function loadEnv(env: NodeJS.ProcessEnv = process.env): LoadedAppEnv {
  return envSchema.parse(env);
}
