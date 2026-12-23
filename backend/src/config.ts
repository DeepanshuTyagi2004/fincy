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

const REQUIRED_IN_PRODUCTION = ['DATABASE_URL', 'JWT_PRIVATE_KEY', 'JWT_PUBLIC_KEY', 'REGISTRY_SALT', 'REGISTRY_PEPPER', 'TRUST_PROXY_HOPS', 'BLOB_BUCKET',
  // Without these, sign-in, Play purchases and on-phone Premium only fail at the first request.
  'FIREBASE_PROJECT_ID', 'GOOGLE_PLAY_PACKAGE_NAME', 'GOOGLE_PLAY_SERVICE_ACCOUNT_JSON', 'ENTITLEMENT_PRIVATE_KEY'] as const;

const EnvSchema = z
  .object({
    /** Fails closed: unset means production. The dev scripts set `development`. */
    NODE_ENV: z.enum(['development', 'test', 'production']).default('production'),
    PORT: z.coerce.number().int().min(0).max(65535).default(3000),
    /**
     * Number of reverse proxies in front of the app (for `req.ip`). Required in production:
     * a wrong 0 behind a load balancer makes every per-IP limit global. Default 0 elsewhere.
     */
    TRUST_PROXY_HOPS: optional
      .transform((v) => (v === undefined ? undefined : Number(v)))
      .pipe(z.number().int().min(0).max(10).optional()),
    /** Defaults to the docker-compose Postgres outside production. */
    DATABASE_URL: optional,

    // Our own access / entitlement tokens (Ed25519, PEM).
    JWT_PRIVATE_KEY: optionalPem,
    JWT_PUBLIC_KEY: optionalPem,

    // Sign-in providers.
    FIREBASE_PROJECT_ID: optional,
    FIREBASE_AUTH_EMULATOR_HOST: optional,
    /** Service-account JSON content (not a path); lets firebase-admin delete users. Without it only token checks work. */
    FIREBASE_SERVICE_ACCOUNT_JSON: optional,
    TRUECALLER_CLIENT_ID: optional,

    // Store verification.
    GOOGLE_PLAY_PACKAGE_NAME: optional,
    GOOGLE_PLAY_SERVICE_ACCOUNT_JSON: optional,
    APPLE_BUNDLE_ID: optional,
    APPLE_ISSUER_ID: optional,
    APPLE_KEY_ID: optional,
    APPLE_PRIVATE_KEY: optionalPem,
    /** Numeric App Store app id; Apple requires it to verify production signed data. */
    APPLE_APP_ID: optional.transform((v) => (v === undefined ? undefined : Number(v))).pipe(z.number().int().positive().optional()),
    /** Sandbox / test purchases count only when true. Default: allowed outside production. */
    STORE_ALLOW_SANDBOX: z.enum(['true', 'false']).optional(),
    /**
     * Comma-separated Fincy user ids of store reviewers. Only these accounts may use sandbox or test
     * purchases where sandbox is off, as in production (DECISIONS #206). Never log it.
     */
    STORE_REVIEWER_USER_IDS: optional
      .transform((v) => v?.split(',').map((id) => id.trim().toLowerCase()) ?? [])
      .pipe(z.array(z.guid())),
    /** Google Pub/Sub push (RTDN): expected OIDC audience and service-account email. */
    GOOGLE_RTDN_AUDIENCE: optional,
    GOOGLE_RTDN_SERVICE_ACCOUNT_EMAIL: optional,

    // On-phone entitlement token (Ed25519, PEM). Separate from the JWT_* pair so
    // rotating or leaking one key never touches the other.
    ENTITLEMENT_PRIVATE_KEY: optionalPem,
    ENTITLEMENT_PUBLIC_KEY: optionalPem,

    /** Salt for the UPI registry hash. */
    REGISTRY_SALT: optional,
    /** Server-only secret (>= 32 chars) keying the stored registry hash (HMAC). Never sent to the app. */
    REGISTRY_PEPPER: optional.pipe(z.string().min(32).optional()),

    /** Private photo storage: a local directory (dev), or an S3 bucket when `BLOB_BUCKET` is set. */
    BLOB_DIR: optional,
    BLOB_BUCKET: optional,
    BLOB_REGION: optional,
  })
  .superRefine((env, ctx) => {
    // Sandbox and production purchases must never mix (SECURITY 4.3): fail closed.
    if (env.NODE_ENV === 'production' && env.STORE_ALLOW_SANDBOX === 'true') {
      ctx.addIssue({ code: 'custom', path: ['STORE_ALLOW_SANDBOX'], message: 'not allowed in production' });
    }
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
  .transform((env) => ({
    ...env,
    TRUST_PROXY_HOPS: env.TRUST_PROXY_HOPS ?? 0,
    DATABASE_URL: env.DATABASE_URL ?? DEV_DATABASE_URL,
    REGISTRY_PEPPER: env.REGISTRY_PEPPER ?? DEV_REGISTRY_PEPPER,
    BLOB_DIR: env.BLOB_DIR ?? 'var/blobs',
    BLOB_REGION: env.BLOB_REGION ?? 'ap-south-1',
    STORE_ALLOW_SANDBOX: env.STORE_ALLOW_SANDBOX === undefined ? env.NODE_ENV !== 'production' : env.STORE_ALLOW_SANDBOX === 'true',
  }));

export type Config = z.infer<typeof EnvSchema>;

/** Reads config from the environment. Fails fast on invalid values. */
export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const result = EnvSchema.safeParse(env);
  if (!result.success) {
    // Print only the variable names that failed, never their values.
    // Every variable is top level: the first path segment names it (a list entry adds its index).
    const keys = new Set(result.error.issues.map((issue) => String(issue.path[0])));
    throw new Error(`Invalid environment variables: ${[...keys].join(', ')}`);
  }
  return result.data;
}
