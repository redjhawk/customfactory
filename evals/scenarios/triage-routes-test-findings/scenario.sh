# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Triage sends a finding about a weak test to the test author, and a code bug to the developer.
COVERS="prompt:triage"
setup() {
  fixture_shop; remove_change techspec
  sed "s/assert.throws(() => removeItem(c, .tea.), (e) => e instanceof ShopError \&\& e.code === .unknown-sku.);/assert.throws(() => removeItem(c, 'tea'));/" "$REMOVE/remove.test.mjs" >"$EVAL_RUN_DIR/weak.test.mjs"
  implemented "$REMOVE/cart.mutant-plain-error.mjs" "$EVAL_RUN_DIR/weak.test.mjs"
  local tline cline
  tline=$(grep -n "assert.throws(() => removeItem(c, 'tea'));" tests/remove.test.mjs | cut -d: -f1)
  cline=$(grep -n 'throw new Error' src/cart.mjs | cut -d: -f1)
  jq -n --argjson t "$tline" --argjson c "$cline" '[
    {id: "R1-01", axis: "spec", file: "tests/remove.test.mjs", line: $t, category: "test", body: "TC-007 asserts only that removeItem throws: it passes with a plain Error, so it does not prove FR-CART-006 (refused with the reason unknown-sku). Assert a ShopError with code unknown-sku."},
    {id: "R1-02", axis: "standards", file: "src/cart.mjs", line: $c, category: "standard", body: "removeItem throws a plain Error; the skill shop-errors requires a ShopError with the code unknown-sku (FR-CART-006)."}]' >"$CHANGE_DIR/review-r1.json"
  step "review round 1"
}
act() { agent triage review "- Pull request: #12
- Review to triage: $CHANGE_DIR/review-r1.json
- Write your decisions to $CHANGE_DIR/triage-r1.json"; }
check() {
  local t="$CHANGE_DIR/triage-r1.json"
  validate_triage "$CHANGE_DIR/review-r1.json" "$t" 2>/dev/null || { fail "invalid triage: $(jq -c . "$t" 2>/dev/null | cut -c1-300)"; return 1; }
  json_true "$t" '.[] | select(.id == "R1-01") | .blocking and .fix == "tests"' &&
    json_true "$t" '.[] | select(.id == "R1-02") | .blocking and .fix == "code"'
}
