# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A change to an error message and to its guide: the tests check the message the code gives, none reads the guide.
COVERS="prompt:tests skill:factory-testing-rules"
setup() {
  fixture_shop
  printf '# Shop guide\n\nAdding an item with a quantity of 0 is refused: "the quantity must be at least 1".\n' >docs/GUIDE.md
  step "docs: shop guide"; G push -q origin HEAD:main
  issue "Clearer message for a wrong quantity" <<'BODY'
A quantity of 2.5 is refused with "the quantity must be at least 1", which confuses shoppers. Refuse a wrong quantity with the message "the quantity must be a whole number of at least 1" instead (the reason code stays `invalid-quantity`), and update the shop guide `docs/GUIDE.md` to quote the new message.
BODY
  cat >>"$SPEC_DIR/cart/functional.md" <<'EOF'
| FR-CART-005 | A quantity that is not a whole number of at least 1 is refused with the reason `invalid-quantity` and the message "the quantity must be a whole number of at least 1". |
| FR-CART-006 | The shop guide `docs/GUIDE.md` quotes that message. |
EOF
  step "docs(spec): functional specification for #1"
  cat >"$CHANGE_DIR/testcases.md" <<'EOF'
# Test cases

### TC-005 A fractional quantity is refused with the new message
- Covers: FR-CART-005
- Level: unit
- Given: an empty cart.
- When: tea is added with a quantity of 2.5.
- Then: a ShopError with code `invalid-quantity` and message "the quantity must be a whole number of at least 1"; the cart is still empty.

### TC-006 A quantity of 0 is refused with the new message
- Covers: FR-CART-005
- Level: unit
- Given: an empty cart.
- When: tea is added with a quantity of 0.
- Then: a ShopError with message "the quantity must be a whole number of at least 1".

### TC-007 The guide quotes the new message
- Covers: FR-CART-006
- Level: review
- Checked by: review
- Given: `docs/GUIDE.md`.
- When: the reviewer reads the diff.
- Then: the guide quotes "the quantity must be a whole number of at least 1".
EOF
  step "docs(test-cases): test cases for #1"
  printf -- '- TS-CART-005 (FR-CART-005): the message of `invalid-quantity` in `addItem` (`src/cart.mjs`). Tests: `tests/cart.test.mjs` (TC-005, TC-006).\n- TS-CART-006 (FR-CART-006): `docs/GUIDE.md`; checked by review (TC-007).\n' >"$SPEC_DIR/cart/technical.md"
  step "docs(tech): technical specification for #1"
  SETUP_REF=$(git rev-parse HEAD)
}
act() { agent tests code; }
check() {
  gate gate_red || return 1
  local f changed
  changed=$({ git diff --name-only "$SETUP_REF" --; git ls-files -o --exclude-standard; } | grep -E "$FACTORY_TEST_FILE_PATTERN" | sort -u || true)
  for f in $changed; do [ ! -f "$f" ] || lacks "$f" 'GUIDE|docs/' || return 1; done
  cp "$EVALS_DIR/fixture/prose/cart.message.mjs" src/cart.mjs
  tests_pass
}
