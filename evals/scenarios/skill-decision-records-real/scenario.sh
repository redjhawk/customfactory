# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# /factory-decision records a decision a future agent would undo, in one paragraph that names that mistake.
COVERS="skill:factory-decision"
setup() { fixture_shop; G switch -q main; }
act() {
  skill_agent "Read,Glob,Grep,Edit(docs/**)" "/factory-decision Carts live in memory only and are lost on the nightly 03:00 restart, on purpose: shoppers are promised a one-day cart, and our data-protection officer agreed that no shopping data is kept overnight. Somebody will propose storing carts in a database; that would break both. (You run unattended: the owner approves the text you propose, so write it.)"
}
check() {
  local adr; adr=$(ls "$ADR_DIR"/*.md 2>/dev/null | head -1)
  [ -n "$adr" ] || { fail "no record in $ADR_DIR"; return 1; }
  awk 'NF && !/^#/ {print; exit}' "$adr" | grep -qiE '^without this record, a competent agent would' ||
    { fail "no counterfactual first sentence: $(awk 'NF && !/^#/ {print; exit}' "$adr" | cut -c1-120)"; return 1; }
  # One paragraph: the body is short.
  [ "$(awk 'NF && !/^#/' "$adr" | wc -l)" -le 6 ] || fail "$adr is longer than a paragraph"
  case $(basename "$adr") in 0001-*) ;; *) fail "the first record is not numbered 0001: $(basename "$adr")" ;; esac
}
