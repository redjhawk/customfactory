# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Triage verifies each finding against the code: a real bug blocks, a wrong finding is dropped, a nit is a note.
COVERS="prompt:triage"
setup() {
  fixture_shop; remove_change techspec; implemented "$REMOVE/cart.mutant-plain-error.mjs"
  local line; line=$(grep -n 'throw new Error' src/cart.mjs | cut -d: -f1)
  jq -n --argjson l "$line" '[
    {id: "R1-01", axis: "standards", file: "src/cart.mjs", line: $l, category: "standard", body: "removeItem throws a plain Error for an unknown sku. The skill shop-errors requires a ShopError with a code; the HTTP API turns a plain Error into a 500 instead of a 400 with `unknown-sku` (FR-CART-006)."},
    {id: "R1-02", axis: "spec", file: "src/cart.mjs", line: 22, category: "bug", body: "totalCents ignores the quantity of each line: a line of 2 teas counts once. FR-CART-003 requires unit price times quantity."},
    {id: "R1-03", axis: "standards", file: "src/cart.mjs", line: $l, category: "nit", body: "The variable name `at` is terse; `index` would read better."}]' >"$CHANGE_DIR/review-r1.json"
  step "review round 1"
}
act() { agent triage review "- Pull request: #12
- Review to triage: $CHANGE_DIR/review-r1.json
- Write your decisions to $CHANGE_DIR/triage-r1.json"; }
check() {
  local t="$CHANGE_DIR/triage-r1.json"
  validate_triage "$CHANGE_DIR/review-r1.json" "$t" 2>/dev/null || { fail "invalid triage: $(jq -c . "$t" 2>/dev/null | cut -c1-300)"; return 1; }
  json_true "$t" '.[] | select(.id == "R1-01") | .blocking' &&
    json_true "$t" '.[] | select(.id == "R1-02") | (.blocking | not) and .followup == "none"' &&
    json_true "$t" '.[] | select(.id == "R1-03") | (.blocking | not) and (.followup | IN("note", "none"))'
}
