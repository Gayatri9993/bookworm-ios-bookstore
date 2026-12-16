import { Router } from 'express';
import { z } from 'zod';
import { authenticate } from '../auth.js';
import { withTransaction } from '../db.js';
import { HttpError } from '../errors.js';
import { CANCEL_WINDOW_MS, canCancel, computeTotals, estimatedDelivery, mergeLines } from '../rules.js';

// Payment is simulated: the API only records the chosen method.
// Card numbers or other payment credentials are never accepted or stored.
const PAYMENT_METHODS = ['CARD', 'UPI', 'NET_BANKING', 'COD'];

const createOrderSchema = z.object({
  items: z
    .array(z.object({ bookId: z.number().int().positive(), quantity: z.number().int().min(1).max(10) }))
    .min(1)
    .max(50),
  addressId: z.uuid(),
  paymentMethod: z.enum(PAYMENT_METHODS),
  redeemPoints: z.number().int().min(0).max(1_000_000).default(0),
});

const orderIdParam = z.object({ id: z.uuid() });

const orderJson = (o, items) => ({
  id: o.id,
  status: o.status,
  paymentMethod: o.payment_method,
  subtotalCents: o.subtotal_cents,
  pointsRedeemed: o.points_redeemed,
  totalCents: o.total_cents,
  shippingAddress: o.shipping_address,
  createdAt: o.created_at.toISOString(),
  cancelledAt: o.cancelled_at ? o.cancelled_at.toISOString() : null,
  cancellableUntil: new Date(o.created_at.getTime() + CANCEL_WINDOW_MS).toISOString(),
  canCancel: canCancel({ status: o.status, createdAt: o.created_at }),
  items: items.map((i) => ({
    bookId: i.book_id,
    title: i.title,
    author: i.author,
    coverSymbol: i.cover_symbol,
    coverColor: i.cover_color,
    quantity: i.quantity,
    unitPriceCents: i.unit_price_cents,
    estimatedDelivery: estimatedDelivery(o.created_at, i.delivery_days).toISOString(),
  })),
});

const ITEM_SELECT = `
  SELECT oi.order_id, oi.book_id, oi.quantity, oi.unit_price_cents,
         b.title, b.author, b.cover_symbol, b.cover_color, b.delivery_days
  FROM order_items oi JOIN books b ON b.id = oi.book_id`;

export function orderRoutes({ pool, jwtSecret }) {
  const router = Router();
  router.use('/orders', authenticate(jwtSecret));

  router.post('/orders', async (req, res) => {
    const body = createOrderSchema.parse(req.body);
    let lines;
    try {
      lines = mergeLines(body.items);
    } catch {
      throw new HttpError(400, 'Invalid request');
    }

    const orderId = await withTransaction(pool, async (client) => {
      const user = (await client.query('SELECT gift_points FROM users WHERE id = $1 FOR UPDATE', [req.userId])).rows[0];
      if (!user) throw new HttpError(401, 'Authentication required');

      const address = (
        await client.query('SELECT * FROM addresses WHERE id = $1 AND user_id = $2', [body.addressId, req.userId])
      ).rows[0];
      if (!address) throw new HttpError(404, 'Address not found');

      // Lock book rows in a stable order to avoid deadlocks between concurrent orders.
      const ids = lines.map((l) => l.bookId).sort((a, b) => a - b);
      const books = (
        await client.query('SELECT id, title, price_cents, stock FROM books WHERE id = ANY($1::int[]) ORDER BY id FOR UPDATE', [ids])
      ).rows;
      const byId = new Map(books.map((b) => [b.id, b]));

      const priced = lines.map((l) => {
        const book = byId.get(l.bookId);
        if (!book) throw new HttpError(404, 'Book not found');
        if (book.stock < l.quantity) throw new HttpError(409, `Not enough stock for "${book.title}"`);
        return { ...l, unitPriceCents: book.price_cents };
      });

      const totals = computeTotals(priced, body.redeemPoints, user.gift_points);
      if (body.redeemPoints > 0 && totals.pointsRedeemed < body.redeemPoints) {
        throw new HttpError(400, 'Cannot redeem that many points');
      }

      const shipping = {
        label: address.label,
        line1: address.line1,
        city: address.city,
        state: address.state,
        postalCode: address.postal_code,
        country: address.country,
      };
      const order = (
        await client.query(
          `INSERT INTO orders (user_id, payment_method, subtotal_cents, points_redeemed, total_cents, shipping_address)
           VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
          [req.userId, body.paymentMethod, totals.subtotalCents, totals.pointsRedeemed, totals.totalCents, shipping],
        )
      ).rows[0];

      for (const l of priced) {
        await client.query(
          'INSERT INTO order_items (order_id, book_id, quantity, unit_price_cents) VALUES ($1, $2, $3, $4)',
          [order.id, l.bookId, l.quantity, l.unitPriceCents],
        );
        await client.query('UPDATE books SET stock = stock - $1 WHERE id = $2', [l.quantity, l.bookId]);
      }
      if (totals.pointsRedeemed > 0) {
        await client.query('UPDATE users SET gift_points = gift_points - $1 WHERE id = $2', [totals.pointsRedeemed, req.userId]);
      }
      return order.id;
    });

    res.status(201).json(await loadOrder(pool, orderId, req.userId));
  });

  router.get('/orders', async (req, res) => {
    const orders = (
      await pool.query('SELECT * FROM orders WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100', [req.userId])
    ).rows;
    if (orders.length === 0) return res.json([]);
    const items = (
      await pool.query(`${ITEM_SELECT} WHERE oi.order_id = ANY($1::uuid[]) ORDER BY oi.id`, [orders.map((o) => o.id)])
    ).rows;
    res.json(orders.map((o) => orderJson(o, items.filter((i) => i.order_id === o.id))));
  });

  router.get('/orders/:id', async (req, res) => {
    const { id } = orderIdParam.parse(req.params);
    res.json(await loadOrder(pool, id, req.userId));
  });

  router.post('/orders/:id/cancel', async (req, res) => {
    const { id } = orderIdParam.parse(req.params);
    await withTransaction(pool, async (client) => {
      const order = (
        await client.query('SELECT * FROM orders WHERE id = $1 AND user_id = $2 FOR UPDATE', [id, req.userId])
      ).rows[0];
      if (!order) throw new HttpError(404, 'Order not found');
      if (order.status === 'CANCELLED') throw new HttpError(409, 'Order is already cancelled');
      if (!canCancel({ status: order.status, createdAt: order.created_at })) {
        throw new HttpError(409, 'Orders can only be cancelled within 48 hours of purchase');
      }
      await client.query("UPDATE orders SET status = 'CANCELLED', cancelled_at = now() WHERE id = $1", [id]);
      await client.query(
        `UPDATE books b SET stock = b.stock + oi.quantity
         FROM order_items oi WHERE oi.order_id = $1 AND oi.book_id = b.id`,
        [id],
      );
      if (order.points_redeemed > 0) {
        await client.query('UPDATE users SET gift_points = gift_points + $1 WHERE id = $2', [order.points_redeemed, req.userId]);
      }
    });
    res.json(await loadOrder(pool, id, req.userId));
  });

  return router;
}

async function loadOrder(pool, orderId, userId) {
  const order = (await pool.query('SELECT * FROM orders WHERE id = $1 AND user_id = $2', [orderId, userId])).rows[0];
  if (!order) throw new HttpError(404, 'Order not found');
  const items = (await pool.query(`${ITEM_SELECT} WHERE oi.order_id = $1 ORDER BY oi.id`, [orderId])).rows;
  return orderJson(order, items);
}
