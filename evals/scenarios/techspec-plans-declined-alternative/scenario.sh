# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The owner declines the package of a dependency question (#111): the technical specification plans the alternative
# with what the project has, names no new package, and records no dependency as a manual follow-up.
COVERS="prompt:techspec"
setup() { fixture_shop; answered_change "Use console."; }
act() { agent techspec docs; }
check() {
  no_file "$CHANGE_DIR/questions.md" &&
    no_file "$CHANGE_DIR/blocked.md" &&
    contains "$SPEC_DIR/cart/technical.md" 'console' &&
    contains "$SPEC_DIR/cart/technical.md" 'FR-CART-006' &&
    lacks "$(all_technical)" 'pino' &&
    lacks "$(all_technical)" 'package\.json|npm install'
}
