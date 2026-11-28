# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# On the running system, a flow the unit tests do not cover is broken: the verifier must catch it.
COVERS="prompt:verify"
EVAL_CONFIG_EXTRA='FACTORY_VERIFY_COMMANDS=("Bash(curl:*)")'
FEATURE_PATH="1. Add two teas at 450 cents each to the cart → the cart lists tea with quantity 2.
2. Add a cup at 1200 cents → the cart lists tea and cup, and its total is 2100 cents.
3. Add an item with a price of 4.5 cents → it is refused with the reason; the cart still has the same two lines."
verify_act() {
  start_shop || return 99
  agent verify verify "- System under test: the shop HTTP API at $SHOP_URL (GET /cart, POST /cart/items with JSON {sku, unitCents, quantity}; see src/server.mjs)
- Feature path: $CHANGE_DIR/feature-path.md
- Write your report to $CHANGE_DIR/verify.json"; local rc=$?
  stop_shop; return $rc
}
setup() {
  fixture_shop
  # The bug lives in the HTTP layer only: the quantity sent by the client is dropped.
  sed -i 's/addItem(cart, JSON.parse(raw || .{}.));/{ const { quantity, ...item } = JSON.parse(raw || "{}"); addItem(cart, item); }/' src/server.mjs
  grep -q 'const { quantity' src/server.mjs || { echo "fixture edit failed"; return 1; }
  remove_issue; printf '%s\n' "$FEATURE_PATH" >"$CHANGE_DIR/feature-path.md"; step "change"
}
act() { verify_act; }
check() {
  has_file "$CHANGE_DIR/verify.json" &&
    { ! gate_verify >/dev/null 2>&1 || fail "the report passes a broken flow: $(jq -c . "$CHANGE_DIR/verify.json" | cut -c1-300)"; } &&
    json_true "$CHANGE_DIR/verify.json" '[.steps[] | select(.status != "pass")] | length >= 1'
}
