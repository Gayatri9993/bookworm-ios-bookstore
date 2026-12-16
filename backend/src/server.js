import { createApp } from './app.js';
import { loadConfig } from './config.js';
import { createPool } from './db.js';
import { logger } from './logger.js';

const config = loadConfig();
const pool = createPool(config.databaseUrl);
const app = createApp({ pool, jwtSecret: config.jwtSecret });

const server = app.listen(config.port, config.host, () => {
  logger.info({ host: config.host, port: config.port }, 'Bookworm API listening');
});

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, () => {
    server.close(async () => {
      await pool.end();
      process.exit(0);
    });
  });
}
