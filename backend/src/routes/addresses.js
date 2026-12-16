import { Router } from 'express';
import { z } from 'zod';
import { authenticate } from '../auth.js';
import { HttpError } from '../errors.js';

const text = (max) => z.string().trim().min(1).max(max);

const addressSchema = z.object({
  label: text(30),
  line1: text(120),
  city: text(60),
  state: text(60),
  postalCode: text(12),
  country: text(60),
});

const addressJson = (r) => ({
  id: r.id,
  label: r.label,
  line1: r.line1,
  city: r.city,
  state: r.state,
  postalCode: r.postal_code,
  country: r.country,
});

export function addressRoutes({ pool, jwtSecret }) {
  const router = Router();
  router.use('/addresses', authenticate(jwtSecret));

  router.get('/addresses', async (req, res) => {
    const { rows } = await pool.query(
      'SELECT * FROM addresses WHERE user_id = $1 ORDER BY label',
      [req.userId],
    );
    res.json(rows.map(addressJson));
  });

  router.post('/addresses', async (req, res) => {
    const a = addressSchema.parse(req.body);
    const count = await pool.query('SELECT count(*)::int AS n FROM addresses WHERE user_id = $1', [req.userId]);
    if (count.rows[0].n >= 10) throw new HttpError(409, 'Address limit reached');
    const { rows } = await pool.query(
      `INSERT INTO addresses (user_id, label, line1, city, state, postal_code, country)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
      [req.userId, a.label, a.line1, a.city, a.state, a.postalCode, a.country],
    );
    res.status(201).json(addressJson(rows[0]));
  });

  return router;
}
