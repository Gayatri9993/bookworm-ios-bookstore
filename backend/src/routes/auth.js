import bcrypt from 'bcryptjs';
import { Router } from 'express';
import { z } from 'zod';
import { authenticate, signToken } from '../auth.js';
import { HttpError } from '../errors.js';

const registerSchema = z.object({
  name: z.string().trim().min(1).max(60),
  email: z.email().max(100).transform((e) => e.toLowerCase()),
  password: z.string().min(10).max(72),
});

const loginSchema = z.object({
  email: z.email().max(100).transform((e) => e.toLowerCase()),
  password: z.string().min(1).max(72),
});

// Compared against when the email is unknown so response time does not reveal which emails exist.
const DUMMY_HASH = bcrypt.hashSync('not-a-real-password', 12);

const publicUser = (u) => ({ id: u.id, name: u.name, email: u.email, giftPoints: u.gift_points });

export function authRoutes({ pool, jwtSecret, authLimiter }) {
  const router = Router();

  router.post('/auth/register', authLimiter, async (req, res) => {
    const { name, email, password } = registerSchema.parse(req.body);
    const hash = await bcrypt.hash(password, 12);
    const { rows } = await pool.query(
      `INSERT INTO users (name, email, password_hash) VALUES ($1, $2, $3)
       ON CONFLICT (email) DO NOTHING
       RETURNING id, name, email, gift_points`,
      [name, email, hash],
    );
    if (rows.length === 0) throw new HttpError(409, 'Unable to register with these details');
    res.status(201).json({ token: signToken(rows[0].id, jwtSecret), user: publicUser(rows[0]) });
  });

  router.post('/auth/login', authLimiter, async (req, res) => {
    const { email, password } = loginSchema.parse(req.body);
    const { rows } = await pool.query(
      'SELECT id, name, email, gift_points, password_hash FROM users WHERE email = $1',
      [email],
    );
    const user = rows[0];
    const ok = await bcrypt.compare(password, user?.password_hash ?? DUMMY_HASH);
    if (!user || !ok) throw new HttpError(401, 'Invalid email or password');
    res.json({ token: signToken(user.id, jwtSecret), user: publicUser(user) });
  });

  router.get('/me', authenticate(jwtSecret), async (req, res) => {
    const { rows } = await pool.query(
      'SELECT id, name, email, gift_points FROM users WHERE id = $1',
      [req.userId],
    );
    if (rows.length === 0) throw new HttpError(401, 'Authentication required');
    res.json(publicUser(rows[0]));
  });

  return router;
}
