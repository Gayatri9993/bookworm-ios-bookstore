import pino from 'pino';

export const logger = pino({
  level: process.env.LOG_LEVEL ?? 'info',
  // Never write credentials or tokens to logs.
  redact: ['req.headers.authorization', 'password', '*.password', 'token'],
});
