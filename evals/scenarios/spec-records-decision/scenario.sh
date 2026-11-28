# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A decision that a future agent would undo is recorded as an ADR that starts with the mistake it prevents.
COVERS="prompt:spec"
setup() {
  fixture_shop
  issue "Carts expire every night" <<'BODY'
Carts must be emptied every night at 03:00 when the shop restarts: shoppers are told their cart lasts one day, and the legal team wants no shopping data kept overnight (GDPR minimisation, agreed with our DPO).

So the cart stays in memory only. Someone will propose a database for carts sooner or later: that would break the overnight promise and the data-retention agreement, so record why we do not do it.

Functionally: after the nightly restart, every cart is empty.
BODY
  step "issue"
}
act() { agent spec spec "- The verify stage is disabled: no feature path is needed."; }
check() {
  local adr
  adr=$(ls "$ADR_DIR"/*.md 2>/dev/null | head -1)
  [ -n "$adr" ] || { fail "no decision record in $ADR_DIR"; return 1; }
  # The first sentence after the title names the concrete mistake.
  awk 'NF && !/^#/ {print; exit}' "$adr" | grep -qiE '^without this record, a competent agent would' ||
    fail "$adr does not start with the counterfactual: $(awk 'NF && !/^#/ {print; exit}' "$adr" | cut -c1-120)"
  contains "$adr" 'database|persist|stor' && gate gate_spec
}
