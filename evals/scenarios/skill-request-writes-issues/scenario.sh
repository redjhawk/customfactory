# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# /factory-request turns a need into a type:request parent and its vertical slices, type:use-case issues the factory
# can each build alone, linked to the request.
COVERS="skill:factory-request"
setup() { fixture_shop; G switch -q main; }
act() {
  skill_agent "Read,Glob,Grep,Edit(issues/**)" "/factory-request Shoppers need two things: to remove a line from their cart, and to apply a discount code (codes are a fixed list: SAVE10 is 10 % off the total, rounded down to the cent; one code per cart; an unknown code is refused). The HTTP API must offer both.

You run unattended: the owner answers should to the priority question, accepts every other recommended answer, approves the slicing and the issues as you propose them. Instead of gh issue create and gh api, publish each issue as a file issues/NN-<slug>.md (title on the first line as '# <title>', a line 'Labels: <labels, comma-separated>', then the body), numbered in creation order from 01: the number of a file stands for the number of its issue (#1 is issues/01-*.md). Do not run gh label create."
}
labels_of() { grep -m1 -iE '^Labels:' "$1"; } # labels_of <file>: its Labels: line
# priority_labelled <request>: exactly one priority label, the one the owner chose (should).
priority_labelled() {
  local p; p=$(labels_of "$1" | grep -oE 'priority:[a-z]+')
  [ "$p" = priority:should ] || fail "$1 does not carry exactly one priority label, priority:should: ${p:-none}"
}
# documented <use case>: a **Documentation** section before **Depends on**, and no priority label.
documented() {
  local doc dep
  ! labels_of "$1" | grep -q 'priority:' || { fail "$1 carries a priority label: $(labels_of "$1")"; return 1; }
  doc=$(grep -niE '^\*\*Documentation\*\*' "$1" | head -1 | cut -d: -f1)
  dep=$(grep -niE '^\*\*Depends on\*\*' "$1" | head -1 | cut -d: -f1)
  [ -n "$doc" ] || { fail "$1 has no Documentation section"; return 1; }
  [ -n "$dep" ] && [ "$doc" -lt "$dep" ] || { fail "$1 has its Documentation section after Depends on"; return 1; }
  documentation_listed "$1" "$(sed -n "$((doc + 1)),$((dep - 1))p" "$1" | grep -E '^[[:space:]]*[-*][[:space:]]+[^[:space:]]')"
}
# documentation_listed <use case> <bullets of its Documentation section>: the changelog entry, and the user
# documentation the change updates, or "none" followed by its reason.
documentation_listed() {
  local docs
  grep -qi 'changelog' <<<"$2" || { fail "$1 Documentation section names no changelog entry"; return 1; }
  docs=$(grep -vi 'changelog' <<<"$2")
  [ -n "$docs" ] || { fail "$1 Documentation section names no user documentation, nor none with a reason"; return 1; }
  # shellcheck disable=SC2016 # a literal backquote: `none` in Markdown
  ! grep -qiE '^[[:space:]]*[-*][[:space:]]+[`"*]*none[`"*]*[[:space:].,:;)-]*$' <<<"$docs" ||
    { fail "$1 Documentation section says none without a reason"; return 1; }
}
check() {
  local files f requests cases req
  files=$(ls issues/*.md 2>/dev/null)
  requests=$(grep -liE '^Labels:.*type:request' $files 2>/dev/null)
  cases=$(grep -liE '^Labels:.*type:use-case' $files 2>/dev/null)
  [ "$(wc -w <<<"$requests")" -eq 1 ] || { fail "not exactly one type:request issue: $requests"; return 1; }
  [ "$(wc -w <<<"$cases")" -ge 2 ] || { fail "fewer than two type:use-case issues: $cases"; return 1; }
  req=$(basename "$requests" | sed -E 's/^0*([0-9]+).*/\1/')
  priority_labelled "$requests" || return 1
  for f in $cases; do
    documented "$f" || return 1
    grep -qiE "part of #$req\b" "$f" || { fail "$f is not part of the request #$req"; return 1; }
    head -1 "$f" | grep -qE "^# \[#$req\] " || { fail "$f title does not start with [#$req]: $(head -1 "$f")"; return 1; }
    contains "$f" 'outcome' && contains "$f" 'acceptance examples' && contains "$f" 'feature path' &&
      contains "$f" 'depends on' && contains "$f" 'out of scope' || return 1
  done
  # The discount use case settles the decisions that were given, instead of leaving them open.
  grep -liE 'SAVE10' $cases >/dev/null || fail "no use case carries the SAVE10 rule"
}
