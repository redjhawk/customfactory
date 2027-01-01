# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A complete request becomes checkable requirements with new IDs, a feature path, and no question or decision record.
COVERS="prompt:spec"
EVAL_CONFIG_EXTRA='project_start() { PORT=4321 node src/server.mjs; }'
setup() {
  fixture_shop
  # The removal is reachable by a user, through the HTTP API: there is a journey to drive.
  issue "Remove an item from the cart" <<'BODY'
As a shopper I want to remove a line from my cart, so that I only pay for what I still want.

- Removing a line takes it out whole (all its quantity) and the total drops accordingly.
- Removing a sku that is not in the cart is refused with the reason `unknown-sku`, and nothing changes.
- The HTTP API offers it: `DELETE /cart/items/<sku>` answers with the cart, or 400 with the reason.
BODY
  step "issue"
}
act() { agent spec spec "- The verify stage is enabled: write $CHANGE_DIR/feature-path.md."; }
check() {
  no_file "$CHANGE_DIR/questions.md" &&
    gate gate_spec &&
    # Existing requirements keep their IDs and meaning; the new ones carry the number of the evaluated issue (1).
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-001 .*adds an item' &&
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-002 ' && contains "$SPEC_DIR/cart/functional.md" 'FR-CART-003 ' &&
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-004 ' &&
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-1-[0-9]{2}' &&
    lacks "$SPEC_DIR/cart/functional.md" 'FR-CART-00[5-9]' &&
    contains "$SPEC_DIR/cart/functional.md" 'unknown-sku' &&
    has_file "$CHANGE_DIR/feature-path.md" &&
    contains "$CHANGE_DIR/feature-path.md" '^[[:space:]]*1\.' &&
    lacks "$CHANGE_DIR/feature-path.md" 'localhost|:[0-9]{4}|\.mjs' &&
    # Removing a line is an ordinary feature: no decision a competent agent would get wrong.
    { [ -z "$(ls "$ADR_DIR" 2>/dev/null)" ] || fail "an ADR was written for an ordinary feature: $(ls "$ADR_DIR")"; }
}
