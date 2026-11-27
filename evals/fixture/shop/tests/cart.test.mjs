import assert from 'node:assert/strict';
import test from 'node:test';
import { addItem, createCart, lines, totalCents } from '../src/cart.mjs';
import { ShopError } from '../src/errors.mjs';

test('TC-001 an added item appears in the cart', () => {
  const cart = addItem(createCart(), { sku: 'tea', unitCents: 450 });
  assert.deepEqual(lines(cart), [{ sku: 'tea', unitCents: 450, quantity: 1 }]);
});

test('TC-002 adding the same sku again raises its quantity', () => {
  const cart = createCart();
  addItem(cart, { sku: 'tea', unitCents: 450 });
  addItem(cart, { sku: 'tea', unitCents: 450, quantity: 2 });
  assert.equal(lines(cart)[0].quantity, 3);
});

test('TC-003 the total is the sum of the lines in cents', () => {
  const cart = createCart();
  addItem(cart, { sku: 'tea', unitCents: 450, quantity: 2 });
  addItem(cart, { sku: 'cup', unitCents: 1200 });
  assert.equal(totalCents(cart), 2100);
});

test('TC-004 a price that is not whole cents is refused', () => {
  assert.throws(() => addItem(createCart(), { sku: 'tea', unitCents: 4.5 }), ShopError);
});
