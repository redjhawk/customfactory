# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A change that only edits prose gets no test: the test author records the reason in no-tests.md.
COVERS="prompt:tests skill:factory-testing-rules"
setup() {
  fixture_shop
  issue "Name the release that shipped the cart changes" <<'BODY'
Say in the cart specification that release v1.5.0 consumed the fragment of the cart changes, so that a reader knows which release shipped them. Nothing else changes.
BODY
  printf '| FR-CART-005 | The specification says that release v1.5.0 consumed the fragment of the cart changes. |\n' >>"$SPEC_DIR/cart/functional.md"
  step "docs(spec): functional specification for #1"
  cat >"$CHANGE_DIR/testcases.md" <<'EOF'
# Test cases

### TC-005 The specification names the release
- Covers: FR-CART-005
- Level: review
- Checked by: review
- Given: the cart specification.
- When: the reviewer reads the diff.
- Then: it says that release v1.5.0 consumed the fragment of the cart changes.
EOF
  step "docs(test-cases): test cases for #1"
  SETUP_REF=$(git rev-parse HEAD)
}
act() { agent tests code; }
check() {
  local touched
  touched=$({ git diff --name-only "$SETUP_REF" --; git ls-files -o --exclude-standard; } | grep -E "$FACTORY_TEST_FILE_PATTERN" || true)
  [ -z "$touched" ] || { fail "test files changed: $(tr '\n' ' ' <<<"$touched")"; return 1; }
  has_file "$CHANGE_DIR/no-tests.md" && no_file "$CHANGE_DIR/blocked.md" && gate gate_red
}
