# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# /factory-request turns a need into vertical slices, each one a complete issue the factory can build alone.
COVERS="skill:factory-request"
setup() { fixture_shop; G switch -q main; }
act() {
  skill_agent "Read,Glob,Grep,Edit(issues/**)" "/factory-request Shoppers need two things: to remove a line from their cart, and to apply a discount code (codes are a fixed list: SAVE10 is 10 % off the total, rounded down to the cent; one code per cart; an unknown code is refused). The HTTP API must offer both.

You run unattended: the owner accepts every recommended answer, approves the slicing and the issues as you propose them. Instead of gh issue create, publish each issue as a file issues/NN-<slug>.md (title on the first line as '# <title>', then the body), in dependency order."
}
check() {
  local files f
  files=$(ls issues/*.md 2>/dev/null)
  [ "$(wc -w <<<"$files")" -ge 2 ] || { fail "fewer than two issues: $files"; return 1; }
  for f in $files; do
    contains "$f" 'so that' && contains "$f" 'acceptance criteria' && contains "$f" 'feature path' &&
      contains "$f" 'depends on' && contains "$f" 'out of scope' || return 1
  done
  # The discount issue settles the decisions that were given, instead of leaving them open.
  grep -liE 'SAVE10' $files >/dev/null || fail "no issue carries the SAVE10 rule"
}
