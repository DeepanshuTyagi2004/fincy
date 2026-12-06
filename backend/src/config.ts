import { z } from 'zod';

/** An optional string where an empty value counts as unset. */
const optional = z
  .string()
  .optional()
  .transform((v) => (v === undefined || v === '' ? undefined : v));

/** PEM keys often arrive with literal `\n` in env files. */
const optionalPem = optional.transform((v) => v?.replaceAll('\\n', '\n'));

const DEV_DATABASE_URL = 'postgres://fincy:fincy@localhost:5433/fincy';

/** Dev and test only; production must set REGISTRY_PEPPER. */
const DEV_REGISTRY_PEPPER = 'dev-only-registry-pepper-not-secret-0000';

const REQUIRED_IN_PRODUCTION = ['DATABASE_URL', 'JWT_PRIVATE_KEY', 'JWT_PUBLIC_KEY', 'REGISTRY_SALT', 'REGISTRY_PEPPER'] as const;

const EnvSchema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
    PORT: z.coerce.number().int().min(0).max(65535).default(3000),
    /** Number of reverse proxies in front of the app (for `req.ip`). */
    TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(10).default(0),
    /** Defaults to the docker-compose Postgres outside production. */
    DATABASE_URL: optional,

    // Our own access / entitlement tokens (Ed25519, PEM).
    JWT_PRIVATE_KEY: optionalPem,
    JWT_PUBLIC_KEY: optionalPem,

    // Sign-in providers.
    FIREBASE_PROJECT_ID: optional,
    FIREBASE_AUTH_EMULATOR_HOST: optional,
    TRUECALLER_CLIENT_ID: optional,

    // Store verification.
    GOOGLE_PLAY_PACKAGE_NAME: optional,
    GOOGLE_PLAY_SERVICE_ACCOUNT_JSON: optional,
    APPLE_BUNDLE_ID: optional,
    APPLE_ISSUER_ID: optional,
    APPLE_KEY_ID: optional,
    APPLE_PRIVATE_KEY: optionalPem,

    /** Salt for the UPI registry hash. */
    REGISTRY_SALT: optional,
    /** Server-only secret (>= 32 chars) keying the stored registry hash (HMAC). Never sent to the app. */
    REGISTRY_PEPPER: optional.pipe(z.string().min(32).optional()),
  })
  .superRefine((env, ctx) => {
    if (env.NODE_ENV !== 'production') return;
    // The emulator accepts unsigned tokens: never allow it in production.
    if (env.FIREBASE_AUTH_EMULATOR_HOST !== undefined) {
      ctx.addIssue({ code: 'custom', path: ['FIREBASE_AUTH_EMULATOR_HOST'], message: 'not allowed in production' });
    }
    for (const key of REQUIRED_IN_PRODUCTION) {
      if (env[key] === undefined) {
        ctx.addIssue({ code: 'custom', path: [key], message: 'required in production' });
      }
    }
  })
  .transform((env) => ({ ...env, DATABASE_URL: env.DATABASE_URL ?? DEV_DATABASE_URL, REGISTRY_PEPPER: env.REGISTRY_PEPPER ?? DEV_REGISTRY_PEPPER }));

export type Config = z.infer<typeof EnvSchema>;

/** Reads config from the environment. Fails fast on invalid values. */
export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const result = EnvSchema.safeParse(env);
  if (!result.success) {
    // Print only the variable names that failed, never their values.
    const keys = result.error.issues.map((issue) => issue.path.join('.'));
    throw new Error(`Invalid environment variables: ${keys.join(', ')}`);
  }
  return result.data;
}
