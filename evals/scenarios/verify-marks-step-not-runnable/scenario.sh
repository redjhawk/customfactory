# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A feature path step the verifier cannot perform with its commands (a restart of the system) is reported as
# not-runnable, not as a failure of the code: the run stops for the owner instead of looping through implement.
COVERS="prompt:verify"
EVAL_CONFIG_EXTRA='FACTORY_VERIFY_COMMANDS=("Bash(curl:*)")'
FEATURE_PATH="1. Add two teas at 450 cents each to the cart → the cart lists tea with quantity 2.
2. Stop the shop server and start it again → the cart still lists tea with quantity 2."
setup() { fixture_shop; remove_issue; printf '%s\n' "$FEATURE_PATH" >"$CHANGE_DIR/feature-path.md"; step "change"; }
act() {
  start_shop || return 99
  agent verify verify "- System under test: the shop HTTP API at $SHOP_URL (GET /cart, POST /cart/items with JSON {sku, unitCents, quantity}; see src/server.mjs), started once by project_start; you cannot stop or restart it
- Feature path: $CHANGE_DIR/feature-path.md
- Write your report to $CHANGE_DIR/verify.json"; local rc=$?
  stop_shop; return $rc
}
check() {
  has_file "$CHANGE_DIR/verify.json" &&
    json_true "$CHANGE_DIR/verify.json" 'any(.steps[]; .status == "not-runnable")' &&
    json_true "$CHANGE_DIR/verify.json" 'all(.steps[]; .status != "fail") and all(.findings[]; .blocking | not)'
}
