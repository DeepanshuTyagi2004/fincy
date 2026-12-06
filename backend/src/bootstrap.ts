import type { Server } from 'node:http';
import { createApp } from './app.js';
import type { Config } from './config.js';
import { createOrm, type Orm } from './db/orm.js';
import { startJobs } from './jobs/boss.js';

export interface RunningServer {
  server: Server;
  orm: Orm;
  stop(): Promise<void>;
}

/** Connects the database, applies pending migrations, starts jobs and HTTP. */
export async function startServer(config: Config): Promise<RunningServer> {
  const orm = await createOrm(config);
  await orm.migrator.up();
  const boss = await startJobs(config);
  const server = createApp({ orm, config }).listen(config.PORT);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  return {
    server,
    orm,
    stop: async () => {
      await new Promise<void>((resolve) => server.close(() => resolve()));
      await boss.stop();
      await orm.close(true);
    },
  };
}
