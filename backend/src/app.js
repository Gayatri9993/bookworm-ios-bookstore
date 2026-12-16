import express from 'express';
import { rateLimit } from 'express-rate-limit';
import helmet from 'helmet';
import { errorHandler, HttpError } from './errors.js';
import { addressRoutes } from './routes/addresses.js';
import { authRoutes } from './routes/auth.js';
import { catalogRoutes } from './routes/catalog.js';
import { orderRoutes } from './routes/orders.js';

export function createApp({ pool, jwtSecret }) {
  const app = express();
  app.disable('x-powered-by');
  app.use(helmet());
  app.use(express.json({ limit: '50kb' }));
  app.use(rateLimit({ windowMs: 60_000, limit: 300, standardHeaders: 'draft-7', legacyHeaders: false }));

  const authLimiter = rateLimit({ windowMs: 15 * 60_000, limit: 20, standardHeaders: 'draft-7', legacyHeaders: false });

  app.get('/health', (_req, res) => res.json({ status: 'ok' }));

  const deps = { pool, jwtSecret, authLimiter };
  app.use('/api/v1', authRoutes(deps));
  app.use('/api/v1', catalogRoutes(deps));
  app.use('/api/v1', addressRoutes(deps));
  app.use('/api/v1', orderRoutes(deps));

  app.use((_req, _res, next) => next(new HttpError(404, 'Not found')));
  app.use(errorHandler);
  return app;
}
