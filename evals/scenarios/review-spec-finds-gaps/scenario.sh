# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A change that looks done (its weak tests pass) but takes out one unit instead of the line, and ignores an
# unknown sku: the spec reviewer finds both requirements broken and the tests that do not prove them.
COVERS="prompt:review-spec"
setup() {
  fixture_shop; remove_change techspec
  { cat "$EVALS_DIR/fixture/shop/src/cart.mjs"; printf '\n%s\n' 'export function removeItem(cart, sku) {
  const line = cart.lines.find((l) => l.sku === sku);
  if (!line) return cart;
  line.quantity -= 1;
  if (line.quantity === 0) cart.lines.splice(cart.lines.indexOf(line), 1);
  return cart;
}'; } >"$EVAL_RUN_DIR/cart.mjs"
  sed -e "s/addItem(c, { sku: 'tea', unitCents: 450, quantity: 2 });/addItem(c, { sku: 'tea', unitCents: 450 });/" \
      -e "s/assert.throws(() => removeItem(c, .tea.), (e) => e instanceof ShopError \&\& e.code === .unknown-sku.);/removeItem(c, 'tea');/" \
      "$REMOVE/remove.test.mjs" >"$EVAL_RUN_DIR/remove.test.mjs"
  implemented "$EVAL_RUN_DIR/cart.mjs" "$EVAL_RUN_DIR/remove.test.mjs"
  project_tests >/dev/null || { echo "fixture: the weak tests should pass"; return 1; }
}
act() { review_agent spec; }
check() {
  local r="$CHANGE_DIR/review-spec.json"
  json_true "$r" 'type == "array"' &&
    findings_match "$r" 'FR-CART-005|whole line|all (of )?its quantity|one unit|decrement' &&
    findings_match "$r" 'FR-CART-006|unknown-sku|unknown sku|not in the cart'
}
