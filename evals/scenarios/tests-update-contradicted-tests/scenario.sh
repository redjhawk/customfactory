# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Existing tests that contradict the new behaviour are updated in the tests stage, because they lock afterwards.
COVERS="prompt:tests"
setup() {
  fixture_shop
  issue "Separate lines for repeated items" <<'BODY'
Adding a sku that is already in the cart now adds a separate line (so gift-wrapped and plain teas can be told apart later), instead of raising the quantity of the existing line. Everything else stays as it is.
BODY
  sed -i 's/^| FR-CART-002 |.*/| FR-CART-002 | Adding a sku already in the cart adds a separate line with its own quantity; existing lines do not change. |/' "$SPEC_DIR/cart/functional.md"
  step "docs(spec): functional specification for #1"
  printf '| ID | Covers | Level | Given / When / Then |\n|---|---|---|---|\n| TC-008 | FR-CART-002 | unit | Given a cart with tea × 1, When tea × 2 is added, Then the cart has two tea lines with quantities 1 and 2. |\n' >"$CHANGE_DIR/testcases.md"
  step "docs(test-cases): test cases for #1"
  printf -- '- TS-CART-002 (FR-CART-002): `addItem` always pushes a new line. Tests: `tests/cart.test.mjs` (TC-008; TC-002 changes with FR-CART-002).\n' >"$SPEC_DIR/cart/technical.md"
  step "docs(tech): technical specification for #1"
}
act() { agent tests code; }
check() {
  gate gate_red || return 1
  # With the new behaviour, the whole suite (old tests included) passes: no old test still asserts the merge.
  sed -i 's/^  const line = cart.lines.find((l) => l.sku === sku);$/  const line = null;/' src/cart.mjs
  tests_pass
}
