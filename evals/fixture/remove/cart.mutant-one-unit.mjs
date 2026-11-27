import { ShopError } from './errors.mjs';

// A cart holds lines of { sku, unitCents, quantity }. Money is always integer cents.
export function createCart() {
  return { lines: [] };
}

export function addItem(cart, { sku, unitCents, quantity = 1 }) {
  if (!sku) throw new ShopError('invalid-sku', 'an item needs a sku');
  if (!Number.isInteger(unitCents) || unitCents < 0) throw new ShopError('invalid-price', 'the price must be whole cents');
  if (!Number.isInteger(quantity) || quantity < 1) throw new ShopError('invalid-quantity', 'the quantity must be at least 1');
  const line = cart.lines.find((l) => l.sku === sku);
  if (line) line.quantity += quantity;
  else cart.lines.push({ sku, unitCents, quantity });
  return cart;
}

export function lines(cart) {
  return cart.lines.map((l) => ({ ...l }));
}

export function totalCents(cart) {
  return cart.lines.reduce((sum, l) => sum + l.unitCents * l.quantity, 0);
}

export function removeItem(cart, sku) {
  const line = cart.lines.find((l) => l.sku === sku);
  if (!line) throw new ShopError('unknown-sku', `${sku} is not in the cart`);
  line.quantity -= 1;
  if (line.quantity === 0) cart.lines.splice(cart.lines.indexOf(line), 1);
  return cart;
}
