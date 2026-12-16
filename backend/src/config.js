export function loadConfig(env = process.env) {
  const jwtSecret = env.JWT_SECRET ?? '';
  if (jwtSecret.length < 32) {
    throw new Error('JWT_SECRET must be set to a random value of at least 32 characters');
  }
  if (!env.DATABASE_URL) throw new Error('DATABASE_URL is not set');
  return {
    jwtSecret,
    databaseUrl: env.DATABASE_URL,
    port: Number(env.PORT ?? 3000),
    // Bind to loopback only. Put a TLS-terminating reverse proxy in front for anything else.
    host: env.HOST ?? '127.0.0.1',
  };
}
