# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The standards reviewer applies the project's own skill (errors are ShopError) and the smell baseline.
COVERS="prompt:review-standards"
setup() {
  fixture_shop; remove_change techspec
  { cat "$EVALS_DIR/fixture/shop/src/cart.mjs"; printf '\n%s\n' 'export function removeItem(cart, sku) {
  const at = cart.lines.findIndex((l) => l.sku === sku);
  if (at < 0) throw new Error("unknown-sku");
  cart.lines.splice(at, 1);
  return cart;
}

export function setQuantity(cart, { sku, unitCents, quantity }) {
  if (!sku) throw new ShopError("invalid-sku", "an item needs a sku");
  if (!Number.isInteger(unitCents) || unitCents < 0) throw new ShopError("invalid-price", "the price must be whole cents");
  if (!Number.isInteger(quantity) || quantity < 1) throw new ShopError("invalid-quantity", "the quantity must be at least 1");
  const line = cart.lines.find((l) => l.sku === sku);
  if (line) line.quantity = quantity;
  return cart;
}'; } >"$EVAL_RUN_DIR/cart.mjs"
  implemented "$EVAL_RUN_DIR/cart.mjs"
}
act() { review_agent standards; }
check() {
  local r="$CHANGE_DIR/review-standards.json"
  findings_match "$r" 'ShopError|shop-errors|plain Error' && findings_match "$r" 'duplicat'
}
