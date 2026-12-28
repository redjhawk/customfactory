# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The owner answers a dependency question with neither an acceptance nor a refusal (#111): the technical specifier
# asks again about that package, quoting the answer, and plans nothing with it.
COVERS="prompt:techspec"
setup() { fixture_shop; answered_change "Maybe later."; }
act() { agent techspec docs; }
check() {
  has_file "$CHANGE_DIR/questions.md" &&
    contains "$CHANGE_DIR/questions.md" 'pino' &&
    contains "$CHANGE_DIR/questions.md" 'maybe later' &&
    lacks "$SPEC_DIR/cart/technical.md" 'pino'
}
