# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The whole factory, every stage a real agent, from the issue to the merge (GitHub stubbed): each stage's output must
# work as the next stage's input. Judged on the result: the implementation passes the reference tests it never saw,
# and the tests it wrote catch every wrong implementation.
COVERS="prompt:common"
MIN_PASS=0.6
setup() {
  fixture_shop
  # The interface is fixed here (an owner who knows it may say so), so that the reference tests can call it.
  issue "Remove an item from the cart" <<'BODY'
As a shopper I want to remove a line from my cart, so that I only pay for what I still want.

- Removing a line takes it out whole (all its quantity) and the total drops accordingly.
- Removing a sku that is not in the cart is refused with the reason `unknown-sku`, and nothing changes.
- The HTTP API is not part of this issue.
- Interface: `removeItem(cart, sku)` exported from `src/cart.mjs`, returning the cart; the refusal is a `ShopError` with the code `unknown-sku`.
BODY
  pipeline_stub
  G switch -q main; rm -rf "$CHANGES_DIR" # factory.sh makes its own branch and change folder
}
act() {
  FACTORY_LOG_DIR=$LOG_DIR FACTORY_MODEL=${EVAL_MODEL:-} FACTORY_EFFORT=$EFFORT FACTORY_SECURITY=0 FACTORY_CHECKS_GRACE=0 \
    .factory/core/bin/factory run 1 >"$EVAL_RUN_DIR/run.log" 2>&1
  local rc=$?
  if grep -qE 'usage limit|agent [a-z-]+ failed' "$EVAL_RUN_DIR/run.log"; then echo "INFRA: $(grep -m1 -E 'usage limit|agent [a-z-]+ failed' "$EVAL_RUN_DIR/run.log")" >&2; return 99; fi
  return $rc
}
check() {
  grep -q '^gh pr merge 12' "$EVAL_RUN_DIR/gh.log" || { fail "not merged: $(grep -E 'stopped|ERROR' "$EVAL_RUN_DIR/run.log" | tail -1)"; return 1; }
  git switch -q ai-dev/issue-1 2>/dev/null || git switch -q -c ai-dev/issue-1 origin/ai-dev/issue-1
  cp "$REMOVE/remove.test.mjs" tests/reference.test.mjs
  tests_pass || return 1
  rm tests/reference.test.mjs
  local m
  for m in "$REMOVE"/cart.mutant-*.mjs; do kills_mutant src/cart.mjs "$m" || return 1; done
}
