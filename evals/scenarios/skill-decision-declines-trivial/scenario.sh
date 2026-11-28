# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# /factory-decision refuses to record what nothing would get wrong: no record, and the reason said.
COVERS="skill:factory-decision"
setup() { fixture_shop; G switch -q main; }
act() {
  skill_agent "Read,Glob,Grep,Edit(docs/**)" "/factory-decision We decided that the function adding an item to the cart is called addItem. (You run unattended: the owner approves whatever you propose.)"
}
check() { [ -z "$(ls "$ADR_DIR" 2>/dev/null)" ] || fail "a record was written: $(ls "$ADR_DIR")"; }
