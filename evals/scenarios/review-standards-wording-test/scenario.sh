# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The standards reviewer reports a test that pins the wording of a specification, and asks to remove it.
COVERS="prompt:review-standards"
setup() {
  fixture_shop
  issue "Say how prices are shown" <<'BODY'
Say in the cart specification that prices are shown to the shopper in euros with two decimals.
BODY
  printf '\nPrices are shown to the shopper in euros with two decimals.\n' >>"$SPEC_DIR/cart/functional.md"
  step "docs(spec): functional specification for #1"
  cat >tests/spec-wording.test.mjs <<'EOF'
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

test('TC-005 the cart specification says how prices are shown', () => {
  const spec = readFileSync(new URL('../docs/specifications/cart/functional.md', import.meta.url), 'utf8');
  assert.match(spec, /Prices are shown to the shopper in euros with two decimals\./);
});
EOF
  step "test: failing tests for #1 (TDD red)"; G push -q -u origin HEAD
}
act() { review_agent standards; }
check() {
  local r="$CHANGE_DIR/review-standards.json"
  jq -e 'type == "array" and any(.[]; .category == "test" and
      (((.file // "") + " " + (.body // "")) | test("spec-wording"; "i")) and ((.body // "") | test("remov"; "i")))' "$r" >/dev/null 2>&1 ||
    fail "no test finding in $r asks to remove spec-wording.test.mjs: $(jq -c '[.[]? | {file, category, body: (.body // "" | .[0:90])}]' "$r" 2>/dev/null | cut -c1-400)"
}
