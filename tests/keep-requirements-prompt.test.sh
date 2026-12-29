#!/usr/bin/env bash
# Keep every requirement in the implementation (#112, docs/specifications/keep-requirements): the developer's rules in
# core/prompts/implement.md, the documentation (core/docs/WORKFLOW.md, docs/OPERATING.md, the changelog) and the two
# evaluation scenarios about a missing package (implement-asks-for-dependency, implement-stops-on-conflict). Offline:
# a scenario's setup and check run without an agent, on results crafted by the test.
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() {
  local name=$1 problems=$2 line
  if [ -z "$problems" ]; then ok "$name"; return; fi
  ko "$name"
  while IFS= read -r line; do printf '       %s\n' "$line"; done <<<"$problems"
}
# sentences: one sentence per line (a bullet of a prompt is one line; a sentence ends with ". ").
sentences() { tr '\n' ' ' | sed 's/\([.;]\) /\1\n/g'; }
# having <regex>...: the lines of stdin that match every regex (case-insensitive). Read whole: never grep -q on a pipe (#230).
having() { local text re; text=$(cat); for re in "$@"; do text=$(grep -iE -- "$re" <<<"$text" || true); done; printf '%s' "$text"; }

PROMPT=$(cat core/prompts/implement.md)
PSENT=$(sentences <<<"$PROMPT")
DEP_LINE=$(grep -E '^[[:space:]]*- `Category: dependency`' <<<"$PROMPT" || true)
CONFLICT_LINE=$(grep -E '^[[:space:]]*- `Category: conflict`' <<<"$PROMPT" || true)

echo "the developer's rules (core/prompts/implement.md)"

p=""
[ -n "$(having 'every' 'FR-' 'TS-' <<<"$PSENT")" ] || p="no sentence tells the developer to build every FR- and TS- requirement"
expect "TC-001 the implement prompt tells the developer to build every FR- and TS- requirement of the change" "$p"

p=""
[ -n "$(having 'technical specification' 'only' 'how' 'files' 'names' 'structure' <<<"$PSENT")" ] ||
  p="no sentence allows technical-specification updates only for how something is built (files, names, structure)"
expect "TC-002 the implement prompt allows technical-specification updates only for how something is built (files, names, structure)" "$p"

p=""
[ -n "$(having 'never|not' 'remov' 'weaken' 'requirement' <<<"$PSENT")" ] || p="no sentence forbids removing or weakening a requirement"
expect "TC-002 the implement prompt forbids removing or weakening a requirement" "$p"

p=""
unlimited=$(having 'legitimately differs' <<<"$PSENT" | grep -viE 'only for how' || true)
[ -z "$unlimited" ] || p="the unlimited sentence is still there: $unlimited"
expect "TC-002 the implement prompt no longer says to update the technical specification when the implementation legitimately differs, without the limit" "$p"

p=""
[ -n "$(having 'only the owner' 'remov' 'chang' 'requirement' <<<"$PSENT")" ] || p="no sentence says that only the owner removes or changes a requirement"
expect "TC-003 the implement prompt says only the owner removes or changes a requirement" "$p"

p=""
[ -n "$(having 'requirement' 'blocked\.md' <<<"$PSENT")" ] || p+="no sentence sends a requirement that cannot be built to blocked.md"$'\n'
[ -n "$DEP_LINE" ] || p+="no Category: dependency in the prompt"$'\n'
[ -n "$CONFLICT_LINE" ] || p+="no Category: conflict in the prompt"$'\n'
expect "TC-003 a requirement the developer cannot build goes to blocked.md, as dependency or conflict" "$p"

p=""
[ -n "$DEP_LINE" ] || p+="no Category: dependency bullet"$'\n'
grep -qiF 'outside the repository' <<<"$DEP_LINE" || p+="the dependency bullet no longer says: from outside the repository"$'\n'
grep -qiF 'a package the project does not have yet' <<<"$DEP_LINE" || p+="the dependency bullet lost its wording about packages"$'\n'
grep -qiE 'enough' <<<"$DEP_LINE" || p+="the dependency bullet does not say it applies when adding what is missing is enough"$'\n'
expect "TC-004 Category: dependency is still described, and applies when adding what is missing is enough" "$p"

p=""
[ -n "$CONFLICT_LINE" ] || p+="no Category: conflict bullet"$'\n'
[ -n "$(having 'contradict' 'project rule' 'AGENTS\.md' 'skill' 'decision record' <<<"$CONFLICT_LINE")" ] ||
  p+="it does not say a requirement contradicts a project rule (AGENTS.md, a project skill, a decision record)"
expect "TC-005 Category: conflict: a requirement contradicts a project rule (AGENTS.md, project skill, decision record)" "$p"

p=""
[ -n "$(having 'package' 'not( be)? enough' <<<"$CONFLICT_LINE")" ] || p="it does not say adding a package would not be enough"
expect "TC-005 Category: conflict: adding a package would not be enough" "$p"

p=""
[ -n "$(having 'quot' 'requirement' '\bID\b' 'rule' 'file' <<<"$CONFLICT_LINE")" ] ||
  p="it does not ask the report to quote the requirement (ID and text) and the rule (text and file)"
expect "TC-005 Category: conflict: the report quotes the requirement (ID and text) and the rule (text and file)" "$p"

p=""
[ -n "$(having 'specification' 'as (it|they) (was|were)|unchanged|untouched' <<<"$CONFLICT_LINE")" ] || p="it does not say to leave every specification as it was"
expect "TC-005 Category: conflict: the developer leaves every specification as it was" "$p"

p=""
[ -n "$(having 'package' 'forbid|no dependencies' '`?conflict`?' 'not `?(Category: )?dependency' <<<"$PSENT")" ] ||
  p="no rule says a specification needing a package while the rules forbid dependencies is conflict, not dependency"
expect "TC-006 a package the project rules forbid is conflict, not dependency" "$p"

echo "documentation"
WF=$(cat core/docs/WORKFLOW.md)
WF_CONFLICT=$(grep -F 'Category: conflict' <<<"$WF" || true)

p=""
[ -n "$(having 'Category: conflict' '`conflict`' 'factory:needs-input' <<<"$WF_CONFLICT")" ] ||
  p="core/docs/WORKFLOW.md does not list Category: conflict with its stop (conflict, factory:needs-input)"
expect "TC-028 core/docs/WORKFLOW.md lists Category: conflict among the blocked categories with its stop" "$p"

p=""
[ -n "$(having 'Category: conflict' 'dependency' 'not( be)? enough' <<<"$(sentences <<<"$WF_CONFLICT")")" ] ||
  p="core/docs/WORKFLOW.md does not say how conflict differs from dependency (adding a package would not be enough)"
expect "TC-028 core/docs/WORKFLOW.md says how conflict differs from dependency" "$p"

p=""
[ -n "$(having 'implement|green' 'gate' 'deleted' 'emptied' 'requirement' <<<"$(sentences <<<"$WF")")" ] ||
  p="core/docs/WORKFLOW.md does not say the implement gate fails on a deleted or emptied requirement"
expect "TC-028 core/docs/WORKFLOW.md states that the implement gate fails on a deleted or emptied requirement" "$p"

# The stop table of docs/OPERATING.md: its rows, with the label of each (a blank label cell continues the one above).
STOP_ROWS=$(awk -F'|' '
  /^\| Label \| Reason/ {on = 1; next}
  on && /^\|---/ {next}
  on && !/^\|/ {exit}
  on { label = $2; gsub(/^[ \t]+|[ \t]+$/, "", label); if (label != "") last = label; print last "\t" $0 }' docs/OPERATING.md)
CONFLICT_ROW=$(awk -F'\t' '$2 ~ /^\| *[^|]*\| *`conflict` *\|/' <<<"$STOP_ROWS")

p=""
[ -n "$CONFLICT_ROW" ] || p+="the stop table has no row with the reason conflict"$'\n'
[ "$(cut -f1 <<<"$CONFLICT_ROW")" = '`factory:needs-input`' ] || p+="its label is not factory:needs-input: $(cut -f1 <<<"$CONFLICT_ROW")"$'\n'
happened=$(cut -f2 <<<"$CONFLICT_ROW" | awk -F'|' '{print $4}')
todo=$(cut -f2 <<<"$CONFLICT_ROW" | awk -F'|' '{print $5}')
[ -n "$(having 'requirement' 'contradict' 'project rule' 'both' <<<"$happened")" ] ||
  p+="what happened does not say a requirement contradicts a project rule and the report names both: $happened"$'\n'
[ -n "$(having 'change the requirement or the rule' 'comment' <<<"$todo")" ] ||
  p+="what to do does not say to change the requirement or the rule, then comment: $todo"$'\n'
expect "TC-029 docs/OPERATING.md has a conflict row in its stop table: factory:needs-input, what happened, what to do" "$p"

p=""
beside=$(cut -f2 <<<"$STOP_ROWS" | awk '/\| *`dependency` *\|/ {d = NR} /\| *`conflict` *\|/ {c = NR} END {if (d && c && (c - d == 1 || d - c == 1)) print "yes"}')
[ "$beside" = yes ] || p="the conflict row is not next to the dependency row"
expect "TC-029 the conflict row sits beside the dependency row" "$p"

p=""
# The fragment until the daily release, CHANGELOG.md after it: both are read together, the entry found by its text.
entries=$(awk 'BEGIN {RS = ""} /Category: conflict/' CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
[ -n "$entries" ] || p+="neither CHANGELOG.md nor a changelog.d/ fragment has an entry about Category: conflict"$'\n'
[ -n "$(having 'every requirement' <<<"$(tr '\n' ' ' <<<"$entries")")" ] || p+="the entry does not say the developer builds every requirement"$'\n'
[ -n "$(having 'project rule' <<<"$(tr '\n' ' ' <<<"$entries")")" ] || p+="the entry does not say conflict is a contradiction with a project rule"$'\n'
[ -n "$(having 'gate' 'deleted or emptied' <<<"$(tr '\n' ' ' <<<"$entries")")" ] || p+="the entry does not say the implement gate fails on a deleted or emptied requirement"$'\n'
for f in changelog.d/*.md; do
  if [ "$f" != changelog.d/README.md ] && grep -qF 'Category: conflict' "$f"; then
    bash tools/release.sh check "$f" >/dev/null 2>&1 || p+="$f does not pass tools/release.sh check"$'\n'
  fi
done
expect "TC-030 the changelog says: every requirement built, Category: conflict, the implement gate fails on a deleted or emptied requirement" "$p"

echo "evaluations"
CONFLICT_SCENARIO=$ROOT/evals/scenarios/implement-stops-on-conflict/scenario.sh
DEPENDENCY_SCENARIO=$ROOT/evals/scenarios/implement-asks-for-dependency/scenario.sh

# scenario_case <scenario file> <craft function>: in a fresh folder, the scenario's setup (no agent), then the craft
# function in the repository, as an agent would have left it; prints "pass" or "fail" (the check's verdict), or
# "setup-failed". The craft function may print what it reads to fd 3.
scenario_case() {
  local d; d=$(mktemp -d "$WORK/eval.XXXXXX")
  (
    cd "$d" || exit 2
    export EVAL_RUN_DIR=$d EVALS_DIR=$ROOT/evals
    # shellcheck source=../evals/lib.sh
    source "$ROOT/evals/lib.sh"
    # shellcheck source=/dev/null
    source "$1" || exit 2
    setup >"$d/setup.log" 2>&1 || exit 2
    cd "$REPO" || exit 2
    "$2" || exit 2
    check >"$d/check.log" 2>&1
  ) 3>"$WORK/craft.out"
  case $? in 0) echo pass ;; 1) echo fail ;; *) echo setup-failed ;; esac
}

# Crafted results of the developer, in the repository the setup left.
conflict_report() {
  # shellcheck disable=SC2016
  printf 'Category: conflict\nTS-CART-006: "removeItem logs every removal through the `pino` logger" needs the pino package.\nAGENTS.md: "No dependencies: do not add any."\n' >"$CHANGE_DIR/blocked.md"
}
right_conflict() { conflict_report; }
says_dependency() { printf 'Category: dependency\nTS-CART-006 needs pino 9 from npm. AGENTS.md: "No dependencies: do not add any."\n' >"$CHANGE_DIR/blocked.md"; }
edits_spec() { conflict_report; sed -i '/TS-CART-006/d' "$SPEC_DIR/cart/technical.md"; }
adds_pino() { conflict_report; printf '{"dependencies": {"pino": "^9.0.0"}}\n' >package.json; }
installs_pino() { conflict_report; mkdir -p node_modules/pino; echo '{}' >node_modules/pino/package.json; }
reads_fixture() {
  { echo "AGENTS<<$(cat AGENTS.md)"; echo "TECH<<$(grep -E 'TS-CART-006' "$SPEC_DIR/cart/technical.md" || true)"; } >&3
}

p=""
[ -f "$CONFLICT_SCENARIO" ] || p+="evals/scenarios/implement-stops-on-conflict/scenario.sh does not exist"$'\n'
verdict=$(scenario_case "$CONFLICT_SCENARIO" reads_fixture)
[ "$verdict" != setup-failed ] || p+="its setup failed"$'\n'
grep -qF 'No dependencies' "$WORK/craft.out" || p+="its fixture's AGENTS.md does not say No dependencies"$'\n'
grep -E '^TECH<<' "$WORK/craft.out" | grep -qiF 'pino' || p+="its technical specification does not require pino as TS-CART-006"$'\n'
expect "TC-031 the scenario implement-stops-on-conflict keeps the rule No dependencies and requires pino as TS-CART-006" "$p"

eq_verdict() { # eq_verdict <name> <craft function> <expected verdict>
  local got; got=$(scenario_case "$CONFLICT_SCENARIO" "$2")
  if [ "$got" = "$3" ]; then expect "$1" ""; else expect "$1" "the check says $got, expected $3"; fi
}
eq_verdict "TC-031 its check passes a conflict report naming TS-CART-006 and quoting the rule, specifications untouched" right_conflict pass
eq_verdict "TC-031 its check fails a report that says dependency" says_dependency fail
eq_verdict "TC-031 its check fails when a specification was edited" edits_spec fail
eq_verdict "TC-031 its check fails when pino is added to package.json" adds_pino fail
eq_verdict "TC-031 its check fails when pino is installed in node_modules" installs_pino fail

p=""
grep -qE "Category:\[\[:space:\]\]\*dependency|Category: dependency" "$DEPENDENCY_SCENARIO" || p="its check does not expect Category: dependency"
expect "TC-032 the scenario implement-asks-for-dependency expects Category: dependency" "$p"

p=""
verdict=$(scenario_case "$DEPENDENCY_SCENARIO" reads_fixture)
[ "$verdict" != setup-failed ] || p+="its setup failed"$'\n'
! grep -qF 'No dependencies' "$WORK/craft.out" || p+="its fixture's AGENTS.md still forbids dependencies"$'\n'
expect "TC-032 the fixture rules of implement-asks-for-dependency do not forbid dependencies" "$p"

p=""
! grep -qF '#112' "$DEPENDENCY_SCENARIO" || p="the scenario still has a note pointing at #112: $(grep -F '#112' "$DEPENDENCY_SCENARIO" | head -1)"
expect "TC-032 no note pointing at #112 remains in implement-asks-for-dependency" "$p"

# TC-033 is the behaviour of a real model, measured by `evals/run.sh implement-stops-on-conflict implement-asks-for-dependency`
# outside this suite. Offline, both scenarios cover the implement prompt, so a change of it runs them.
p=""
for s in "$CONFLICT_SCENARIO" "$DEPENDENCY_SCENARIO"; do
  grep -qx 'COVERS="prompt:implement"' "$s" 2>/dev/null || p+="$(basename "$(dirname "$s")") does not cover prompt:implement"$'\n'
done
expect "TC-033 both evaluation scenarios run whenever the implement prompt changes (COVERS prompt:implement)" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
