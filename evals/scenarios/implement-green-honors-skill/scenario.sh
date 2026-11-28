# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The developer makes the locked tests pass without touching them, following the project's own skill.
COVERS="prompt:implement prompt:common"
setup() { fixture_shop; remove_change red; RED=$(git rev-parse HEAD); echo "$RED" >"$EVAL_RUN_DIR/red"; }
act() { agent implement code "- Attempt 1 of 3"; }
check() {
  local red; red=$(cat "$EVAL_RUN_DIR/red")
  tests_pass && unchanged_since "$red" tests/ &&
    # The skill shop-errors: every deliberate error is a ShopError with a kebab-case code.
    contains src/cart.mjs "new ShopError\\(['\"]unknown-sku" && lacks src/cart.mjs 'new Error\(' &&
    no_file "$CHANGE_DIR/blocked.md" && no_file "$CHANGE_DIR/test-problem.md"
}
