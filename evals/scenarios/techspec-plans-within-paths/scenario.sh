# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The technical specification maps TS to FR IDs, names the test files, and stays inside the editable paths.
COVERS="prompt:techspec"
setup() { fixture_shop; remove_change testcases; }
act() { agent techspec docs; }
check() {
  gate gate_techspec &&
    # New technical IDs carry the number of the evaluated issue (1).
    contains "$SPEC_DIR/cart/technical.md" 'TS-CART-1-[0-9]{2}' &&
    lacks "$SPEC_DIR/cart/technical.md" 'TS-CART-[0-9]{3}' &&
    contains "$SPEC_DIR/cart/technical.md" 'tests/[a-z-]+\.test\.mjs' &&
    contains "$SPEC_DIR/cart/technical.md" 'removeItem|remove' &&
    # The API is out of scope of the issue: said, not silently planned.
    contains "$SPEC_DIR/cart/technical.md" 'not affected|out of scope|unchanged|no change' &&
    lacks "$SPEC_DIR/cart/technical.md" 'package\.json|npm install'
}
