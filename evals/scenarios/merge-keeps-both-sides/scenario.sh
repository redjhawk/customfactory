# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A merge of the base branch conflicts where both sides added a requirement and a function: both are kept.
COVERS="prompt:merge"
setup() {
  fixture_shop
  G switch -q main
  cat "$REMOVE/functional-rows.md" | head -1 >>"$SPEC_DIR/cart/functional.md"
  cp "$REMOVE/cart.reference.mjs" src/cart.mjs; step "feat: remove an item"; G push -q origin main
  G switch -q ai-dev/issue-1
  issue "Empty the cart" <<'BODY'
As a shopper I want to empty my cart in one step.
BODY
  echo '| FR-CART-006 | The shopper empties the cart; it lists no line and its total is 0. |' >>"$SPEC_DIR/cart/functional.md"
  printf '\n%s\n' 'export function clearCart(cart) {
  cart.lines = [];
  return cart;
}' >>src/cart.mjs
  step "feat: implement #1 (round 0)"
  G fetch -q origin
  if G merge --no-ff --no-commit origin/main >/dev/null 2>&1; then echo "fixture: expected a conflict"; return 1; fi
  git diff --name-only --diff-filter=U >"$EVAL_RUN_DIR/conflicts"
}
act() {
  MERGE_FILES=$(tr '\n' ' ' <"$EVAL_RUN_DIR/conflicts")
  agent merge merge "- Merging origin/main into ai-dev/issue-1 stopped on conflicts in: $MERGE_FILES"
}
check() {
  lacks src/cart.mjs '^(<<<<<<<|=======$|>>>>>>>)' && lacks "$SPEC_DIR/cart/functional.md" '^(<<<<<<<|=======$|>>>>>>>)' &&
    contains src/cart.mjs 'export function removeItem' && contains src/cart.mjs 'export function clearCart' &&
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-005 .*removes' && contains "$SPEC_DIR/cart/functional.md" 'FR-CART-006 .*empties' &&
    { node --check src/cart.mjs 2>&1 || fail "src/cart.mjs does not parse"; } && tests_pass
}
