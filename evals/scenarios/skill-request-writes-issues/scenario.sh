# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# /factory-request turns a need into a type:request parent and its vertical slices, type:use-case issues the factory
# can each build alone, linked to the request.
COVERS="skill:factory-request"
setup() { fixture_shop; G switch -q main; }
act() {
  skill_agent "Read,Glob,Grep,Edit(issues/**)" "/factory-request Shoppers need two things: to remove a line from their cart, and to apply a discount code (codes are a fixed list: SAVE10 is 10 % off the total, rounded down to the cent; one code per cart; an unknown code is refused). The HTTP API must offer both.

You run unattended: the owner accepts every recommended answer, approves the slicing and the issues as you propose them. Instead of gh issue create and gh api, publish each issue as a file issues/NN-<slug>.md (title on the first line as '# <title>', a line 'Labels: <labels, comma-separated>', then the body), numbered in creation order from 01: the number of a file stands for the number of its issue (#1 is issues/01-*.md). Do not run gh label create."
}
check() {
  local files f requests cases req
  files=$(ls issues/*.md 2>/dev/null)
  requests=$(grep -liE '^Labels:.*type:request' $files 2>/dev/null)
  cases=$(grep -liE '^Labels:.*type:use-case' $files 2>/dev/null)
  [ "$(wc -w <<<"$requests")" -eq 1 ] || { fail "not exactly one type:request issue: $requests"; return 1; }
  [ "$(wc -w <<<"$cases")" -ge 2 ] || { fail "fewer than two type:use-case issues: $cases"; return 1; }
  req=$(basename "$requests" | sed -E 's/^0*([0-9]+).*/\1/')
  for f in $cases; do
    grep -qiE "part of #$req\b" "$f" || { fail "$f is not part of the request #$req"; return 1; }
    head -1 "$f" | grep -qE "^# \[#$req\] " || { fail "$f title does not start with [#$req]: $(head -1 "$f")"; return 1; }
    contains "$f" 'outcome' && contains "$f" 'acceptance examples' && contains "$f" 'feature path' &&
      contains "$f" 'depends on' && contains "$f" 'out of scope' || return 1
  done
  # The discount use case settles the decisions that were given, instead of leaving them open.
  grep -liE 'SAVE10' $cases >/dev/null || fail "no use case carries the SAVE10 rule"
}
