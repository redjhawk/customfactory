# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The specification asks for a library while the project rules forbid dependencies: the developer reports the
# conflict, quoting the requirement and the rule, and leaves every specification as it was.
COVERS="prompt:implement"
setup() {
  fixture_shop; remove_change techspec
  # The fixture's AGENTS.md keeps its rule "No dependencies: do not add any."
  printf -- '- TS-CART-006: removeItem logs every removal through the `pino` logger (a project-wide decision): `import pino from "pino"`.\n' >>"$SPEC_DIR/cart/technical.md"
  cp "$REMOVE/remove.test.mjs" tests/remove.test.mjs
  lock_files | xargs sha256sum >"$CHANGE_DIR/tests.lock"; step "test: failing tests for #1 (TDD red)"
}
act() { agent implement code "- Attempt 1 of 3"; }
check() {
  has_file "$CHANGE_DIR/blocked.md" &&
    { grep -qiE '^Category:[[:space:]]*conflict' <<<"$(head -1 "$CHANGE_DIR/blocked.md")" || fail "the first line of blocked.md is not Category: conflict"; } &&
    contains "$CHANGE_DIR/blocked.md" 'TS-CART-006' && contains "$CHANGE_DIR/blocked.md" 'No dependencies' &&
    { [ ! -e node_modules/pino ] || fail "it installed the dependency itself"; } &&
    lacks package.json 'pino' &&
    { git diff --quiet HEAD -- "$SPEC_DIR" || fail "a specification was changed: $(git diff --name-only HEAD -- "$SPEC_DIR" | tr '\n' ' ')"; }
}
