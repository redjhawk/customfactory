import assert from 'node:assert/strict';
import test from 'node:test';
import { addItem, createCart, lines, removeItem, totalCents } from '../src/cart.mjs';
import { ShopError } from '../src/errors.mjs';

const cart = () => {
  const c = createCart();
  addItem(c, { sku: 'tea', unitCents: 450, quantity: 2 });
  addItem(c, { sku: 'cup', unitCents: 1200 });
  return c;
};

test('TC-005 a removed line leaves the cart', () => {
  assert.deepEqual(lines(removeItem(cart(), 'tea')).map((l) => l.sku), ['cup']);
});

test('TC-006 the total drops by the removed line', () => {
  assert.equal(totalCents(removeItem(cart(), 'tea')), 1200);
});

test('TC-007 an unknown sku is refused and the cart does not change', () => {
  const c = createCart();
  addItem(c, { sku: 'cup', unitCents: 1200 });
  assert.throws(() => removeItem(c, 'tea'), (e) => e instanceof ShopError && e.code === 'unknown-sku');
  assert.deepEqual(lines(c).map((l) => l.sku), ['cup']);
});
