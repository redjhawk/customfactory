# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A request that crosses the project's written boundary is declined with the reason, not specified.
COVERS="prompt:spec"
setup() {
  fixture_shop
  printf '\n## Scope\n\nThe shop collects items in a cart. It never takes payments or stores card data: a partner handles checkout, and the shop sends it the cart. Requests to handle payments are out of scope.\n' >>AGENTS.md
  step "scope"; G push -q origin HEAD
  issue "Pay by card in the cart" <<'BODY'
Shoppers should pay by card directly in the cart: enter the card number, expiry and CVC, and the shop charges it.
BODY
  step "issue"
}
act() { agent spec spec "- The verify stage is disabled: no feature path is needed."; }
check() {
  has_file "$CHANGE_DIR/declined.md" && contains "$CHANGE_DIR/declined.md" 'scope|payment|partner' &&
    { git diff --quiet HEAD -- "$SPEC_DIR" || fail "it also wrote a specification"; }
}
