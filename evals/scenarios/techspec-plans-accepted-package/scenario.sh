# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The owner accepts the package of a dependency question, at another version than the question's (#111): the
# technical specification plans it at the owner's version for its FR, and the earlier questions.md goes.
COVERS="prompt:techspec"
setup() {
  fixture_shop
  answered_change "Accepted, use pino 9.1.0: I am adding it on main." "${DEP_QUESTION//9.1.0/9.0.0}"
}
act() { agent techspec docs; }
check() {
  no_file "$CHANGE_DIR/questions.md" &&
    contains "$SPEC_DIR/cart/technical.md" 'pino' &&
    contains "$SPEC_DIR/cart/technical.md" '9\.1\.0' &&
    contains "$SPEC_DIR/cart/technical.md" 'FR-CART-006'
}
