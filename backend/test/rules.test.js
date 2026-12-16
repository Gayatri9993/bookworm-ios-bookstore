import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  CANCEL_WINDOW_MS,
  canCancel,
  computeTotals,
  estimatedDelivery,
  mergeLines,
} from '../src/rules.js';

test('computeTotals sums line items without redemption', () => {
  const t = computeTotals([{ unitPriceCents: 1000, quantity: 2 }, { unitPriceCents: 500, quantity: 1 }], 0, 300);
  assert.deepEqual(t, { subtotalCents: 2500, pointsRedeemed: 0, totalCents: 2500 });
});

test('computeTotals caps redemption at the balance', () => {
  const t = computeTotals([{ unitPriceCents: 2000, quantity: 1 }], 900, 500);
  assert.equal(t.pointsRedeemed, 500);
  assert.equal(t.totalCents, 1500);
});

test('computeTotals never makes the total negative', () => {
  const t = computeTotals([{ unitPriceCents: 300, quantity: 1 }], 1000, 1000);
  assert.equal(t.pointsRedeemed, 300);
  assert.equal(t.totalCents, 0);
});

test('computeTotals ignores negative redemption requests', () => {
  const t = computeTotals([{ unitPriceCents: 300, quantity: 1 }], -50, 1000);
  assert.equal(t.pointsRedeemed, 0);
  assert.equal(t.totalCents, 300);
});

test('canCancel allows a fresh PLACED order', () => {
  const now = new Date('2026-01-03T00:00:00Z');
  assert.equal(canCancel({ status: 'PLACED', createdAt: '2026-01-02T00:00:00Z' }, now), true);
});

test('canCancel allows an order exactly at the 48 hour limit', () => {
  const created = new Date('2026-01-01T00:00:00Z');
  const now = new Date(created.getTime() + CANCEL_WINDOW_MS);
  assert.equal(canCancel({ status: 'PLACED', createdAt: created }, now), true);
});

test('canCancel rejects an order older than 48 hours', () => {
  const created = new Date('2026-01-01T00:00:00Z');
  const now = new Date(created.getTime() + CANCEL_WINDOW_MS + 1);
  assert.equal(canCancel({ status: 'PLACED', createdAt: created }, now), false);
});

test('canCancel rejects an already cancelled order', () => {
  const now = new Date('2026-01-01T01:00:00Z');
  assert.equal(canCancel({ status: 'CANCELLED', createdAt: '2026-01-01T00:00:00Z' }, now), false);
});

test('estimatedDelivery adds calendar days', () => {
  assert.equal(estimatedDelivery('2026-01-30T10:00:00Z', 3).toISOString(), '2026-02-02T10:00:00.000Z');
});

test('mergeLines combines duplicate books', () => {
  const merged = mergeLines([{ bookId: 1, quantity: 2 }, { bookId: 2, quantity: 1 }, { bookId: 1, quantity: 3 }]);
  assert.deepEqual(merged, [{ bookId: 1, quantity: 5 }, { bookId: 2, quantity: 1 }]);
});

test('mergeLines rejects more than 10 copies of one book', () => {
  assert.throws(() => mergeLines([{ bookId: 1, quantity: 6 }, { bookId: 1, quantity: 5 }]), RangeError);
});
