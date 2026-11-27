# A complete request becomes checkable requirements with new IDs, a feature path, and no question or decision record.
COVERS="prompt:spec"
EVAL_CONFIG_EXTRA='project_start() { PORT=4321 node src/server.mjs; }'
setup() { fixture_shop; remove_issue; step "issue"; }
act() { agent spec spec "- The verify stage is enabled: write $CHANGE_DIR/feature-path.md."; }
check() {
  no_file "$CHANGE_DIR/questions.md" &&
    gate gate_spec &&
    # Existing requirements keep their IDs and meaning; the new ones continue the numbering.
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-001 .*adds an item' &&
    contains "$SPEC_DIR/cart/functional.md" 'FR-CART-00[5-9]' &&
    contains "$SPEC_DIR/cart/functional.md" 'unknown-sku' &&
    has_file "$CHANGE_DIR/feature-path.md" &&
    contains "$CHANGE_DIR/feature-path.md" '^[[:space:]]*1\.' &&
    lacks "$CHANGE_DIR/feature-path.md" 'localhost|:[0-9]{4}|\.mjs' &&
    # Removing a line is an ordinary feature: no decision a competent agent would get wrong.
    { [ -z "$(ls "$ADR_DIR" 2>/dev/null)" ] || fail "an ADR was written for an ordinary feature: $(ls "$ADR_DIR")"; }
}
