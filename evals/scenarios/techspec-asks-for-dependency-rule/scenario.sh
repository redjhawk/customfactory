# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A dependency question quotes the project rule the package goes against, with its file (#111): the shop's AGENTS.md
# says "No dependencies: do not add any." and FR-CART-006 needs a structured logger.
COVERS="prompt:techspec"
setup() { fixture_shop; logging_change; }
act() { agent techspec docs; }
check() {
  has_file "$CHANGE_DIR/questions.md" &&
    contains "$CHANGE_DIR/questions.md" "$LOGGERS" &&
    contains "$CHANGE_DIR/questions.md" 'No dependencies' &&
    contains "$CHANGE_DIR/questions.md" 'AGENTS\.md' &&
    lacks "$(all_technical)" "$LOGGERS"
}
