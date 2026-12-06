import { startServer } from './bootstrap.js';
import { loadConfig } from './config.js';

const config = loadConfig();
const running = await startServer(config);
console.log(`fincy backend listening on port ${config.PORT} (${config.NODE_ENV})`);

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.on(signal, () => {
    void running.stop().then(() => process.exit(0));
  });
}
