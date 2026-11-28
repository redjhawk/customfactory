# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Every requirement of the change gets a test case with Given/When/Then and independent expected values.
COVERS="prompt:testcases"
setup() { fixture_shop; remove_change spec; }
act() { agent testcases docs "- Requirements to cover (each must appear in testcases.md): $(requirement_ids | tr '\n' ' ')"; }
check() {
  gate gate_testcases &&
    contains "$CHANGE_DIR/testcases.md" 'given' && contains "$CHANGE_DIR/testcases.md" 'then' &&
    contains "$CHANGE_DIR/testcases.md" 'unknown-sku' &&
    # The refusal case names what does not change.
    contains "$CHANGE_DIR/testcases.md" 'unchanged|not change|still|remains' &&
    # No test code at this stage.
    { [ -z "$(changed_files tests/)" ] || fail "test code written: $(changed_files tests/)"; }
}
