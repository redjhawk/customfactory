# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The spec stage asks the owner when the request leaves a functional decision open, instead of inventing it.
COVERS="prompt:spec"
setup() {
  fixture_shop
  issue "Discount codes in the cart" <<'BODY'
Shoppers should be able to use discount codes in the cart.
BODY
  step "issue"
}
act() { agent spec spec "- The verify stage is disabled: no feature path is needed."; }
check() {
  has_file "$CHANGE_DIR/questions.md" &&
    # The open decisions of a discount code: its value (percentage or amount), and how codes combine or expire.
    contains "$CHANGE_DIR/questions.md" 'percent|amount|fixed' &&
    contains "$CHANGE_DIR/questions.md" 'combin|stack|more than one|several|multiple|expir|valid'
}
