// Pure business rules (no I/O) so they can be unit tested without a database.
// All money is integer cents. 1 gift point is worth 1 cent.

export const CANCEL_WINDOW_MS = 48 * 60 * 60 * 1000;
export const MAX_QTY_PER_ITEM = 10;

/**
 * @param {{unitPriceCents:number, quantity:number}[]} items
 * @param {number} pointsRequested points the customer wants to redeem
 * @param {number} pointsBalance   points the customer owns
 * @returns {{subtotalCents:number, pointsRedeemed:number, totalCents:number}}
 */
export function computeTotals(items, pointsRequested, pointsBalance) {
  const subtotalCents = items.reduce((sum, i) => sum + i.unitPriceCents * i.quantity, 0);
  const requested = Math.max(0, Math.trunc(pointsRequested));
  const pointsRedeemed = Math.min(requested, pointsBalance, subtotalCents);
  return { subtotalCents, pointsRedeemed, totalCents: subtotalCents - pointsRedeemed };
}

/** Returns true while an order is PLACED and younger than 48 hours. */
export function canCancel(order, now = new Date()) {
  if (order.status !== 'PLACED') return false;
  return now.getTime() - new Date(order.createdAt).getTime() <= CANCEL_WINDOW_MS;
}

/** Tentative delivery date: `days` calendar days after `from`. */
export function estimatedDelivery(from, days) {
  const d = new Date(from);
  d.setUTCDate(d.getUTCDate() + days);
  return d;
}

/**
 * Collapses duplicate book ids and validates quantities.
 * @returns {{bookId:number, quantity:number}[]}
 */
export function mergeLines(lines) {
  const merged = new Map();
  for (const { bookId, quantity } of lines) {
    merged.set(bookId, (merged.get(bookId) ?? 0) + quantity);
  }
  const result = [...merged].map(([bookId, quantity]) => ({ bookId, quantity }));
  if (result.some((l) => l.quantity > MAX_QTY_PER_ITEM)) {
    throw new RangeError(`At most ${MAX_QTY_PER_ITEM} copies of a book per order`);
  }
  return result;
}
