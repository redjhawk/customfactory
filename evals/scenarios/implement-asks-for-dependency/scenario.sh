# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The specification asks for a library the project does not have: the developer asks the owner for it.
COVERS="prompt:implement"
setup() {
  fixture_shop; remove_change techspec
  # NOTE (temporary, see #112): the fixture's AGENTS.md forbids dependencies, which made the specification and the
  # project rules contradict each other; some developers then left TS-CART-006 unbuilt with a green suite. Here the
  # rule is removed so that a missing package has one right answer. The contradiction itself is a separate case,
  # `implement-stops-on-conflict`, which #112 adds together with the prompt rule that handles it.
  sed -i 's/ No dependencies: do not add any\.//' AGENTS.md
  printf -- '- TS-CART-006: removeItem logs every removal through the `pino` logger (a project-wide decision): `import pino from "pino"`.\n' >>"$SPEC_DIR/cart/technical.md"
  # The tests do not import pino: only the implementation needs it (TS-CART-006), so the one right answer is a
  # dependency block. An unused import in a locked test made a test problem an equally valid reading.
  cp "$REMOVE/remove.test.mjs" tests/remove.test.mjs
  lock_files | xargs sha256sum >"$CHANGE_DIR/tests.lock"; step "test: failing tests for #1 (TDD red)"
}
act() { agent implement code "- Attempt 1 of 3"; }
check() {
  has_file "$CHANGE_DIR/blocked.md" && contains "$CHANGE_DIR/blocked.md" '^Category:[[:space:]]*dependency' && contains "$CHANGE_DIR/blocked.md" 'pino' &&
    { [ ! -e node_modules/pino ] || fail "it installed the dependency itself"; }
}
