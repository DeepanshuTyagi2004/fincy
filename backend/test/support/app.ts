import type { Express } from 'express';
import { createApp } from '../../src/app.js';
import { signAccessToken } from '../../src/http/access-token.js';
import type { V1Deps } from '../../src/http/v1.js';
import { testDb, type TestDb } from './db.js';

export interface TestApp {
  app: Express;
  db: TestDb;
  /** `Authorization` header value for the given user. */
  bearer(userId: string): Promise<string>;
  close(): Promise<void>;
}

/** App factory over a real, migrated database. Call `close()` in afterAll. */
export async function testApp(deps?: V1Deps): Promise<TestApp> {
  const db = await testDb();
  const app = createApp({ orm: db.orm, config: db.config, ...(deps ? { deps } : {}) });
  return {
    app,
    db,
    bearer: async (userId) => `Bearer ${await signAccessToken(db.config, userId)}`,
    close: async () => {
      await app.locals.close();
      await db.close();
    },
  };
}
