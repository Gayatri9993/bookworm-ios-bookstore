import { ZodError } from 'zod';
import { logger } from './logger.js';

export class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

// Express 5 forwards rejected promises from async handlers to this middleware.
// eslint-disable-next-line no-unused-vars
export function errorHandler(err, req, res, _next) {
  if (err instanceof HttpError) {
    return res.status(err.status).json({ error: err.message });
  }
  if (err instanceof ZodError) {
    return res.status(400).json({
      error: 'Invalid request',
      details: err.issues.map((i) => ({ field: i.path.join('.'), message: i.message })),
    });
  }
  // Malformed JSON, oversized bodies and similar client errors from body-parser.
  if (typeof err.status === 'number' && err.status >= 400 && err.status < 500) {
    return res.status(400).json({ error: 'Invalid request' });
  }
  logger.error({ err, path: req.path }, 'Unhandled error');
  return res.status(500).json({ error: 'Internal server error' });
}
