import { z } from 'zod';

const EnvSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
});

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
