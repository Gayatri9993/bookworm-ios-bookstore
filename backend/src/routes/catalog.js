import { Router } from 'express';
import { z } from 'zod';
import { authenticate } from '../auth.js';
import { HttpError } from '../errors.js';
import { estimatedDelivery } from '../rules.js';

const BOOK_SELECT = `
  SELECT b.id, b.title, b.author, b.description, b.price_cents, b.rating, b.stock,
         b.delivery_days, b.cover_symbol, b.cover_color,
         c.id AS category_id, c.name AS category, br.id AS brand_id, br.name AS brand
  FROM books b
  JOIN categories c ON c.id = b.category_id
  JOIN brands br ON br.id = b.brand_id`;

export const bookJson = (r) => ({
  id: r.id,
  title: r.title,
  author: r.author,
  description: r.description,
  priceCents: r.price_cents,
  rating: Number(r.rating),
  stock: r.stock,
  deliveryDays: r.delivery_days,
  estimatedDelivery: estimatedDelivery(new Date(), r.delivery_days).toISOString(),
  coverSymbol: r.cover_symbol,
  coverColor: r.cover_color,
  categoryId: r.category_id,
  category: r.category,
  brandId: r.brand_id,
  brand: r.brand,
});

const listQuery = z.object({
  category: z.coerce.number().int().positive().optional(),
  brand: z.coerce.number().int().positive().optional(),
  q: z.string().trim().max(100).optional(),
});

const idParam = z.object({ id: z.coerce.number().int().positive() });

const escapeLike = (s) => s.replace(/[\\%_]/g, (c) => `\\${c}`);

export function catalogRoutes({ pool, jwtSecret }) {
  const router = Router();

  router.get('/categories', async (_req, res) => {
    const { rows } = await pool.query('SELECT id, name FROM categories ORDER BY name');
    res.json(rows);
  });

  router.get('/brands', async (_req, res) => {
    const { rows } = await pool.query('SELECT id, name FROM brands ORDER BY name');
    res.json(rows);
  });

  router.get('/books', async (req, res) => {
    const { category, brand, q } = listQuery.parse(req.query);
    const { rows } = await pool.query(
      `${BOOK_SELECT}
       WHERE ($1::int IS NULL OR b.category_id = $1)
         AND ($2::int IS NULL OR b.brand_id = $2)
         AND ($3::text IS NULL OR b.title ILIKE $3 OR b.author ILIKE $3)
       ORDER BY b.title`,
      [category ?? null, brand ?? null, q ? `%${escapeLike(q)}%` : null],
    );
    res.json(rows.map(bookJson));
  });

  // Defined before /books/:id so "recommendations" is not parsed as an id.
  router.get('/books/recommendations', authenticate(jwtSecret), async (req, res) => {
    const { rows } = await pool.query(
      `${BOOK_SELECT}
       WHERE b.stock > 0
         AND b.id NOT IN (
           SELECT oi.book_id FROM order_items oi
           JOIN orders o ON o.id = oi.order_id
           WHERE o.user_id = $1 AND o.status = 'PLACED')
       ORDER BY (b.category_id IN (
           SELECT b2.category_id FROM order_items oi
           JOIN orders o ON o.id = oi.order_id
           JOIN books b2 ON b2.id = oi.book_id
           WHERE o.user_id = $1 AND o.status = 'PLACED')) DESC,
         b.rating DESC, b.id
       LIMIT 8`,
      [req.userId],
    );
    res.json(rows.map(bookJson));
  });

  router.get('/books/:id', async (req, res) => {
    const { id } = idParam.parse(req.params);
    const { rows } = await pool.query(`${BOOK_SELECT} WHERE b.id = $1`, [id]);
    if (rows.length === 0) throw new HttpError(404, 'Book not found');
    const book = bookJson(rows[0]);
    const related = await pool.query(
      `${BOOK_SELECT}
       WHERE b.id <> $1 AND (b.category_id = $2 OR b.brand_id = $3)
       ORDER BY (b.category_id = $2) DESC, b.rating DESC, b.id
       LIMIT 6`,
      [id, book.categoryId, book.brandId],
    );
    res.json({ ...book, related: related.rows.map(bookJson) });
  });

  return router;
}
