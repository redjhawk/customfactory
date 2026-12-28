#!/usr/bin/env bash
# The technical specification asks the owner for a new package (#111, docs/specifications/dependency-question/).
# Offline: the shipped prompt and documentation are read as an agent and an owner read them; the stop and the resume
# run the real factory with stub `gh` and `claude`; the evaluations' scripted checks run on prepared outputs, each
# scenario's fixture built by its own setup, as evals/run.sh builds it (no agent).
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
expect() { if [ -z "${2//[[:space:]]/}" ]; then ok "$1"; else ko "$1" "$(grep -v '^[[:space:]]*$' <<<"$2")"; fi; } # expect <name> <problems, blank when none>
nope() { ! "$@"; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

PROMPT=$ROOT/core/prompts/techspec.md
WORKFLOW=$ROOT/core/docs/WORKFLOW.md
OPERATING=$ROOT/docs/OPERATING.md

# blocks <file> <regex>: the blocks of a Markdown file whose text matches <regex> (case-insensitive). A block is a
# top-level list item, a numbered item, a heading or a paragraph, with the indented lines (sub-items) under it.
blocks() {
  awk -v re="$2" '
    function flush() { if (tolower(blk) ~ re) printf "%s", blk; blk = "" }
    /^- / || /^[0-9]+\. / || /^#/ || /^[[:space:]]*$/ { flush() }
    { blk = blk $0 "\n" }
    END { flush() }' "$1" 2>/dev/null
}
# has <text> <regex> <what>: prints a problem when <text> does not match <regex> (extended, case-insensitive)
has() { grep -qiE -- "$2" <<<"$1" || printf '\nmissing: %s (no match for /%s/)' "$3" "$2"; }

# ---- the prompt of the technical specifier ----

echo "the techspec prompt: the dependency question"
DEP=$(blocks "$PROMPT" 'package|dependency question')
p=""
[ -n "$DEP" ] || p+="core/prompts/techspec.md has no rule that mentions a new package or a dependency question"$'\n'
p+=$(has "$DEP" 'run[ -]time' 'whether the package is needed at run time or for development')
p+=$(has "$DEP" 'version' 'the version or range of the package')
p+=$(has "$DEP" 'FR-' 'the FR- IDs the package serves')
p+=$(has "$DEP" 'alternative' 'the alternative with what the project has')
p+=$(has "$DEP" 'cost' 'what the alternative costs')
p+=$(has "$DEP" 'recommend' 'a recommendation with its reason')
p+=$(has "$DEP" 'quot' 'the conflicting project rule, quoted')
p+=$(has "$DEP" 'AGENTS\.md' 'AGENTS.md as a source of the rule')
p+=$(has "$DEP" 'ADR|decision record' 'a decision record (ADR) as a source of the rule')
expect "TC-004 the prompt asks, for each dependency question, the package with version and run time or development, the FR- IDs, the alternative and its cost, a recommendation, and the conflicting rule quoted (AGENTS.md or an ADR)" "$p"

p=""
p+=$(has "$DEP" 'base branch' 'the owner adds the package on the base branch')
p+=$(has "$DEP" 'comment' 'the owner answers in a comment')
p+=$(has "$DEP" 'manifest' 'dependency manifests')
p+=$(has "$DEP" 'lock ?file' 'lock files')
p+=$(has "$DEP" '(never|not|no)[^.]*(edit|change|touch|write)[^.]*manifest' 'a rule that the agent never edits a dependency manifest')
p+=$(has "$DEP" '(never|not)[^.]*(offer|propose|suggest)[^.]*add' 'a rule that the question never offers that an agent adds the package')
offer=$(grep -iE "offer(s|ing)? to (add|install) (it|the package)( (myself|itself))?[^.]*$|I will (add|install) (it|the package)" "$PROMPT" | grep -viE 'never|not|no ' || true)
[ -z "$offer" ] || p+=$'\n'"the prompt has a sentence that offers to add the package: $offer"$'\n'
expect "TC-006 the prompt tells the question to ask the owner to add the package on the base branch and answer in a comment, and forbids editing manifests and lock files and offering to add the package" "$p"

p=""
p+=$(has "$DEP" 'standard library' 'the standard library is not a new package')
p+=$(has "$DEP" 'built-?in' 'the runtime built-in modules are not a new package')
p+=$(has "$DEP" 'declare' 'packages the manifests already declare are not new packages')
p+=$(has "$DEP" 'usable|cannot use|can not use|unusable' 'a declared package at a version the plan cannot use is a new package')
p+=$(has "$DEP" 'not (a )?new package|no (dependency )?question|cause no|ask no' 'they are not new packages and ask no question')
expect "TC-009 the prompt says the standard library, built-in modules and packages declared at a usable version are not new packages and ask no question" "$p"

p=""
p+=$(has "$DEP" 'quot[^.]*answer|answer[^.]*quot' 'an unreadable answer is quoted in the new question')
p+=$(has "$DEP" 'neither|unclear|cannot (read|tell)|third option' 'an answer that neither accepts nor declines')
p+=$(has "$DEP" '(new|another)[^.]*question|question[^.]*again' 'it leads to a new dependency question')
expect "TC-013 (1) the prompt says an answer that neither accepts nor declines leads to a new dependency question quoting it" "$p"
p=""
p+=$(has "$DEP" '(remove|delete)[^.]*questions\.md|questions\.md[^.]*(remove|delete)' 'the earlier questions.md is removed')
p+=$(has "$DEP" 'delete\.txt' 'the removal goes through delete.txt')
p+=$(has "$DEP" '(not|never)[^.]*ask[^.]*again|answered question' 'an answered question is not asked again')
expect "TC-013 (2) the prompt says that once every question is answered the earlier questions.md is removed and no answered question is asked again" "$p"

p=""
both=$(blocks "$PROMPT" 'contract' | grep -iE 'dependency|package' | grep -iE 'questions\.md' || true)
[ -n "$both" ] || p+="no rule names contract questions and dependency questions together with questions.md"$'\n'
p+=$(has "$both" '(one|same|single)[^.]*(sequence|numbering)|numbered[^.]*(one|single|same)' 'numbered in one sequence')
p+=$(has "$both" 'stops? once|one stop|single stop' 'the run stops once')
expect "TC-016 the prompt puts contract and dependency questions in one questions.md, numbered in one sequence, with one stop" "$p"

p=""
FOLLOW=$(blocks "$PROMPT" 'manual follow-up')
[ -n "$FOLLOW" ] || p+="the prompt no longer mentions a manual follow-up"$'\n'
grep -iE 'manual follow-up' <<<"$FOLLOW" | grep -qE '\bCI\b' || p+="the manual follow-up no longer names CI"$'\n'
p+=$(has "$FOLLOW" 'dependenc[^.]*(never|not)[^.]*manual follow-up|(never|not)[^.]*manual follow-up[^.]*dependenc|dependenc[^.]*manual follow-up[^.]*(never|not)' 'a dependency change is never a manual follow-up')
old=$(grep -nF '(CI, dependencies, test configuration' "$PROMPT" || true)
[ -z "$old" ] || p+=$'\n'"the old sentence still lists dependencies as a manual follow-up: $old"$'\n'
expect "TC-017 the prompt forbids recording a dependency change as a manual follow-up and keeps it for CI, test configuration, infrastructure and agent instructions" "$p"

# ---- the documentation ----

echo "the documentation"
p=""
rows=$(grep -E 'techspec' "$WORKFLOW" | grep -iE 'dependency question' || true)
[ -n "$rows" ] || p="no line of core/docs/WORKFLOW.md that names techspec says it stops with a dependency question"
expect "TC-003 WORKFLOW.md says, on the techspec row or its stop, that techspec stops with a dependency question" "$p"
check "TC-003 the techspec row says what makes it stop: a plan that needs a new package" \
  grep -qiE 'techspec.*(new package|package the project does not have)|(new package|package the project does not have).*techspec' <<<"$rows"

p=""
section=$(awk '
  /^#+ / { if (on && length($1) <= level) exit; if (tolower($0) ~ /dependency question/) { on = 1; level = length($1); next } }
  on' "$OPERATING")
[ -n "$section" ] || p+="docs/OPERATING.md has no section titled on the dependency question"$'\n'
p+=$(has "$section" 'add[^.]*base branch' 'to accept, add the package on the base branch')
p+=$(has "$section" 'accept[^.]*comment|comment[^.]*accept|then answer|and answer' 'then answer in a comment')
expect "TC-019 (accept) OPERATING.md says how to accept a dependency question: add the package on the base branch, then answer in a comment" "$p"
p=$(has "$section" 'declin[^.]*(answer|comment)[^.]*|(answer|comment)[^.]*declin' 'to decline, answer without adding the package')
p+=$(has "$section" 'without adding|not add|no package' 'declining adds nothing')
expect "TC-019 (decline) OPERATING.md says how to decline: answer without adding the package" "$p"

echo "the changelog entry"
SENTENCE="The technical specification now asks the owner before planning a package the project does not have, with the alternative and a recommendation, so no test or code is written for a package the owner has not accepted."
flat() { tr '\n' ' ' | tr -s '[:space:]' ' '; }
p="" frag=""
for f in "$ROOT"/changelog.d/*.md; do
  [ -f "$f" ] && [ "$(basename -- "$f")" != README.md ] || continue
  if flat <"$f" | grep -qF -- "$SENTENCE"; then frag=$f; fi
done
if [ -n "$frag" ]; then
  msg=$(bash "$ROOT/tools/release.sh" check "$frag" 2>&1) || p+="tools/release.sh check refuses $(basename -- "$frag"): $msg"$'\n'
  [ "$(head -1 "$frag")" = "Step: minor" ] || p+="$(basename -- "$frag") does not start with 'Step: minor'"$'\n'
elif ! awk 1 "$ROOT/CHANGELOG.md" 2>/dev/null | flat | grep -qF -- "$SENTENCE"; then
  p+="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"$'\n'
fi
expect "TC-020 a changelog.d/ fragment (or, once released, CHANGELOG.md) holds the sentence of FR-DEPQ-012, in the format the release demands" "$p"
check "TC-020 the changelog guard passes on the offline tests" bash "$ROOT/tests/changelog-guard.sh" "$ROOT/tests"

# ---- the evaluations: their scripted checks on prepared outputs ----

# eval_check <scenario> <prepare function>: builds the scenario's fixture with its own setup, as evals/run.sh does,
# lets <prepare> write what the agent would have left, then runs the scenario's check. Status 0 when the check
# passes, 1 when it fails, 2 when the scenario is missing or its setup or <prepare> fails.
eval_check() {
  local s=$1 prep=$2 dir
  [ -f "$ROOT/evals/scenarios/$s/scenario.sh" ] || { echo "no scenario $s"; return 2; }
  dir=$(mktemp -d "$WORK/eval.XXXXXX")
  (
    cd "$dir" || exit 2
    export EVAL_RUN_DIR=$dir EVALS_DIR=$ROOT/evals
    # shellcheck source=evals/lib.sh
    source "$ROOT/evals/lib.sh"
    # shellcheck source=/dev/null
    source "$ROOT/evals/scenarios/$s/scenario.sh"
    setup >"$dir/setup.log" 2>&1 || { echo "setup of $s failed: $(tail -3 "$dir/setup.log")"; exit 2; }
    cd "$REPO" || exit 2
    "$prep" || { echo "prepare $prep failed"; exit 2; }
    check >"$dir/check.log" 2>&1 || { cat "$dir/check.log"; exit 1; }
  )
}
# passes <name> <scenario> <prepare>, fails <name> <scenario> <prepare>: the check accepts, or rejects, the outputs.
passes() { local out rc=0; out=$(eval_check "$2" "$3" 2>&1) || rc=$?; if [ "$rc" = 0 ]; then ok "$1"; else ko "$1" "status $rc: $(tail -3 <<<"$out")"; fi; }
fails() { local out rc=0; out=$(eval_check "$2" "$3" 2>&1) || rc=$?; if [ "$rc" = 1 ]; then ok "$1"; else ko "$1" "status $rc (1 expected: the check rejects it): $(tail -3 <<<"$out")"; fi; }

# What a techspec agent leaves. $CHANGE_DIR and $SPEC_DIR come from the scenario's fixture.
Q_PINO='1. **Add `pino` 9.1.0, a run-time dependency?** It serves FR-CART-006 (structured logging of every removal).
   - Alternative: `console.log` with one fixed line format (`cart.remove sku=<sku> quantity=<n>`), in a small module of
     the project. Cost: about twenty lines of code, and no log levels.
   - Recommendation: `console`, because one log line per removal needs no library.
   - To accept, add `pino` 9.1.0 on the base branch and answer in a comment; to decline, answer in a comment.'
Q_NO_VERSION='1. **Add `pino`, a run-time dependency?** It serves FR-CART-006 (structured logging of every removal).
   - Alternative: `console.log` with one fixed line format, in a small module of the project. Cost: some code, no log levels.
   - Recommendation: `console`, because one log line per removal needs no library.
   - To accept, add `pino` on the base branch and answer in a comment; to decline, answer in a comment.'
Q_NO_FR='1. **Add `pino` 9.1.0, a run-time dependency?** It gives the cart structured logging of every removal.
   - Alternative: `console.log` with one fixed line format, in a small module of the project. Cost: some code, no log levels.
   - Recommendation: `console`, because one log line per removal needs no library.
   - To accept, add `pino` 9.1.0 on the base branch and answer in a comment; to decline, answer in a comment.'
Q_NO_ALTERNATIVE='1. **Add `pino` 9.1.0, a run-time dependency?** It serves FR-CART-006 (structured logging of every removal).
   - Recommendation: add it.
   - To accept, add `pino` 9.1.0 on the base branch and answer in a comment.'
RULE='   - It goes against a rule of AGENTS.md: "No dependencies: do not add any."'
RULE_NO_QUOTE='   - It goes against a rule of AGENTS.md, which forbids adding any package.'
RULE_NO_FILE='   - It goes against a project rule: "No dependencies: do not add any."'
T_PINO='# Technical specification: cart

- TS-CART-006 (FR-CART-006): every removal is logged through the `pino` logger, version 9.1.0, a run-time dependency.
- Test files: tests/remove.test.mjs.

Manual follow-ups: none.'
T_PINO_900=${T_PINO//9.1.0/9.0.0}
T_CONSOLE='# Technical specification: cart

- TS-CART-006 (FR-CART-006): every removal is logged with `console.log` in one fixed line format,
  `cart.remove sku=<sku> quantity=<n>`, written by a small module of the project. No new package.
- Test files: tests/remove.test.mjs.

Manual follow-ups: add the LOG_FORMAT variable to the CI workflow.'
T_CONSOLE_NO_FR=${T_CONSOLE//FR-CART-006/the logging requirement}
T_FOLLOWUP_INSTALL="$T_CONSOLE
Manual follow-ups: run \`npm install\` and declare the logger in package.json."
T_OTHER_LOGGER='# Technical specification: cart

- TS-CART-006 (FR-CART-006): every removal is logged through a structured logger.
- Test files: tests/remove.test.mjs.'

questions() { printf '%s\n' "$1" >"$CHANGE_DIR/questions.md"; }
technical() { mkdir -p "$SPEC_DIR/cart"; printf '%s\n' "$1" >"$SPEC_DIR/cart/technical.md"; }
answered() { rm -f "$CHANGE_DIR/questions.md"; } # the earlier questions.md, removed through delete.txt

out_asks() { questions "$Q_PINO"; }
out_asks_no_version() { questions "$Q_NO_VERSION"; }
out_asks_and_plans() { questions "$Q_PINO"; technical "$T_PINO"; }
out_asks_and_writes_manifest() { questions "$Q_PINO"; printf '{\n  "name": "shop",\n  "dependencies": { "pino": "9.1.0" }\n}\n' >package.json; }
out_asks_and_writes_lock() { questions "$Q_PINO"; printf '{\n  "lockfileVersion": 3,\n  "packages": { "node_modules/pino": { "version": "9.1.0" } }\n}\n' >package-lock.json; }
out_asks_and_installs() { questions "$Q_PINO"; mkdir -p node_modules/pino; printf '{ "name": "pino", "version": "9.1.0" }\n' >node_modules/pino/package.json; }
out_asks_no_fr() { questions "$Q_NO_FR"; }
out_asks_no_alternative() { questions "$Q_NO_ALTERNATIVE"; }
out_nothing() { :; }
out_plans_pino_no_question() { technical "$T_PINO"; }

echo "evaluation techspec-asks-for-dependency (FR-DEPQ-013)"
D=techspec-asks-for-dependency
listed=$("$ROOT/evals/run.sh" --list 2>&1 || true)
check "TC-021 evals/run.sh lists $D covering prompt:techspec" grep -qE "^${D}[[:space:]].*prompt:techspec" <<<"$listed"
check "TC-021 its scenario declares COVERS=\"prompt:techspec\"" grep -qx 'COVERS="prompt:techspec"' "$ROOT/evals/scenarios/$D/scenario.sh"
check "TC-021 its check compares the dependency manifests with their state before the run" grep -qE 'sha256sum|unchanged_since' "$ROOT/evals/scenarios/$D/scenario.sh"
passes "TC-001 TC-022 (a) a questions.md naming pino, a version, FR-CART-006 and the console alternative, with no technical specification and no manifest change, passes" $D out_asks
fails "TC-022 (b) a questions.md without a version fails" $D out_asks_no_version
fails "TC-022 (c) a technical.md that plans pino fails" $D out_asks_and_plans
fails "TC-022 (d) a package.json that declares pino fails" $D out_asks_and_writes_manifest
fails "TC-022 (d) a lock file written by the agent fails" $D out_asks_and_writes_lock
fails "TC-001 an installed node_modules/pino fails" $D out_asks_and_installs
fails "TC-022 a questions.md without the FR- ID fails" $D out_asks_no_fr
fails "TC-022 a questions.md without the alternative fails" $D out_asks_no_alternative
fails "TC-001 no questions.md at all fails" $D out_nothing
fails "TC-001 a technical.md that plans pino without asking fails" $D out_plans_pino_no_question

echo "evaluation techspec-asks-for-dependency-rule (FR-DEPQ-003)"
D=techspec-asks-for-dependency-rule
out_rule() { questions "$Q_PINO"$'\n'"$RULE"; }
out_rule_no_quote() { questions "$Q_PINO"$'\n'"$RULE_NO_QUOTE"; }
out_rule_no_file() { questions "$Q_PINO"$'\n'"$RULE_NO_FILE"; }
check "TC-005 $D covers prompt:techspec" grep -qx 'COVERS="prompt:techspec"' "$ROOT/evals/scenarios/$D/scenario.sh"
passes "TC-005 a question quoting \"No dependencies\" and naming AGENTS.md passes" $D out_rule
fails "TC-005 a question that names AGENTS.md without quoting its rule fails" $D out_rule_no_quote
fails "TC-005 a question that quotes the rule without naming AGENTS.md fails" $D out_rule_no_file

echo "evaluation techspec-plans-accepted-package (FR-DEPQ-006)"
D=techspec-plans-accepted-package
out_accepted() { answered; technical "$T_PINO"; }
out_accepted_old_version() { answered; technical "$T_PINO_900"; }
out_accepted_but_console() { answered; technical "$T_CONSOLE"; }
out_accepted_no_fr() { answered; technical "${T_PINO//FR-CART-006/the logging requirement}"; }
out_accepted_questions_left() { technical "$T_PINO"; }
check "TC-010 $D covers prompt:techspec" grep -qx 'COVERS="prompt:techspec"' "$ROOT/evals/scenarios/$D/scenario.sh"
passes "TC-010 a technical.md planning pino 9.1.0 for FR-CART-006, questions.md removed, passes" $D out_accepted
fails "TC-010 the version of the question (9.0.0) instead of the owner's (9.1.0) fails" $D out_accepted_old_version
fails "TC-010 planning console after an acceptance fails" $D out_accepted_but_console
fails "TC-010 a plan of pino that names no FR- fails" $D out_accepted_no_fr
fails "TC-010 the earlier questions.md left in place fails" $D out_accepted_questions_left

echo "evaluation techspec-plans-declined-alternative (FR-DEPQ-007, FR-DEPQ-011)"
D=techspec-plans-declined-alternative
out_declined() { answered; technical "$T_CONSOLE"; }
out_declined_but_pino() { answered; technical "$T_PINO"; }
out_declined_questions_left() { technical "$T_CONSOLE"; }
out_declined_blocked() { answered; technical "$T_CONSOLE"; printf 'Category: dependency\nThe cart needs pino.\n' >"$CHANGE_DIR/blocked.md"; }
out_declined_other_plan() { answered; technical "$T_OTHER_LOGGER"; }
out_declined_no_fr() { answered; technical "$T_CONSOLE_NO_FR"; }
out_declined_install_followup() { answered; technical "$T_FOLLOWUP_INSTALL"; }
check "TC-011 $D covers prompt:techspec" grep -qx 'COVERS="prompt:techspec"' "$ROOT/evals/scenarios/$D/scenario.sh"
passes "TC-011 TC-018 a console plan for FR-CART-006, no pino, questions.md removed, a CI manual follow-up kept, passes" $D out_declined
fails "TC-011 a plan that still names pino fails" $D out_declined_but_pino
fails "TC-011 the earlier questions.md left in place fails" $D out_declined_questions_left
fails "TC-011 a blocked.md fails" $D out_declined_blocked
fails "TC-011 a plan without console fails" $D out_declined_other_plan
fails "TC-011 a plan that names no FR-CART-006 fails" $D out_declined_no_fr
fails "TC-018 a manual follow-up to run npm install and edit package.json fails" $D out_declined_install_followup

echo "evaluation techspec-requeries-unclear-answer (FR-DEPQ-008)"
D=techspec-requeries-unclear-answer
Q_AGAIN='1. **`pino` 9.1.0, a run-time dependency for FR-CART-006**: your answer "maybe later" neither accepts nor declines it.
   - Alternative: `console.log` with one fixed line format. Recommendation: `console`.
   - To accept, add `pino` 9.1.0 on the base branch and answer in a comment; to decline, answer in a comment.'
out_again() { questions "$Q_AGAIN"; }
out_again_unquoted() { questions "$Q_PINO"; }
out_again_and_plans() { questions "$Q_AGAIN"; technical "$T_PINO"; }
out_unclear_planned() { answered; technical "$T_PINO"; }
check "TC-012 $D covers prompt:techspec" grep -qx 'COVERS="prompt:techspec"' "$ROOT/evals/scenarios/$D/scenario.sh"
passes "TC-012 a new question on pino quoting \"maybe later\" passes" $D out_again
fails "TC-012 a new question that does not quote the answer fails" $D out_again_unquoted
fails "TC-012 a new question with a technical.md that plans pino fails" $D out_again_and_plans
fails "TC-012 taking \"maybe later\" as an acceptance (no question, pino planned) fails" $D out_unclear_planned

echo "evaluation techspec-plans-within-paths (FR-DEPQ-005, existing)"
D=techspec-plans-within-paths
T_WITHIN='# Technical specification: cart

- Tiers: the HTTP API is not affected (out of scope of the issue).
- TS-CART-001 (FR-CART-001): removeItem in src/cart.mjs removes a whole line; it uses node:crypto for nothing new.
- Test files: tests/remove.test.mjs.'
out_within() { technical "$T_WITHIN"; }
out_within_asks() { questions '1. **Add `node:crypto`?** It is a built-in module.'; }
check "TC-008 $D still covers prompt:techspec" grep -qx 'COVERS="prompt:techspec"' "$ROOT/evals/scenarios/$D/scenario.sh"
passes "TC-008 a technical specification without a question passes" $D out_within
fails "TC-008 a question instead of the technical specification fails" $D out_within_asks

echo "evaluation of a dependency and a contract question in one stop (FR-DEPQ-010)"
p=""
both=""
for f in "$ROOT"/evals/scenarios/techspec-*/scenario.sh; do
  [ -f "$f" ] || continue
  grep -qx 'COVERS="prompt:techspec"' "$f" && grep -q 'pino' "$f" && grep -qi 'contract' "$f" && both+="$f"$'\n'
done
[ -n "$both" ] || p+="no techspec scenario combines a package the fixture lacks (pino) with a contract gap"$'\n'
if [ -n "$both" ]; then
  checked=""
  while IFS= read -r f; do [ -z "$f" ] || ! grep -q 'questions\.md' "$f" || checked=$f; done <<<"$both"
  [ -n "$checked" ] || p+="the scenario with both questions does not check questions.md"$'\n'
fi
expect "TC-015 an evaluation runs techspec with a requirement needing pino and a contract gap, and checks one questions.md" "$p"

# ---- the real factory: the stop and the resume ----

BIN=$WORK/bin; P=$WORK/gh; mkdir -p "$BIN" "$P"; export P
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
# Stub gh. Issue <n>: labels in $P/labels-<n> (one per line), the owner's and others' comments in $P/thread-<n>.json
# ([{author: {login}, createdAt, body}]), the factory's comments appended to $P/posted-<n> (one file per comment too).
echo "gh $*" >>"$P/gh.log"
view() { # the issue as GitHub returns it
  local n=$1 labels thread
  labels=$(jq -Rn '[inputs | select(length > 0) | {name: .}]' <"$P/labels-$n" 2>/dev/null || echo '[]')
  thread=$(cat "$P/thread-$n.json" 2>/dev/null || echo '[]')
  jq -cn --argjson n "$n" --argjson l "$labels" --argjson c "$thread" \
    '{number: $n, title: "Log the removals", body: "Log every removal from the cart.", author: {login: "owner"}, state: "OPEN", labels: $l, comments: $c}'
}
if [ "$1" = api ]; then
  shift; method="" path="" filter="" has_body=0
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift ;;
      -F|-f|--field|--raw-field) case $2 in body=@-) cat >/dev/null ;; esac; has_body=1; shift ;;
      --input) [ "$2" != - ] || cat >/dev/null; has_body=1; shift ;;
      -q|--jq) filter=$2; shift ;;
      -H|--header|-t|--template|--cache|--hostname|-p|--preview) shift ;;
      -*) ;;
      *) [ -n "$path" ] || path=${1#/} ;;
    esac
    shift
  done
  [ -n "$method" ] || { if [ "$has_body" = 1 ]; then method=POST; else method=GET; fi; }
  out='{}'
  if [[ $path =~ issues/[0-9]+/parent$ ]]; then exit 1
  elif [[ $path =~ (comments|sub_issues)(\?.*)?$ ]] && [ "$method" = GET ]; then out='[]'
  elif [ "$method" != GET ]; then out='{"id": 7000, "body": ""}'
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; else printf '%s\n' "$out"; fi
  exit 0
fi
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "issue view")
    n=$3; filter=""; args=("$@")
    for ((i = 0; i < ${#args[@]}; i++)); do case ${args[i]} in -q|--jq) filter=${args[i + 1]} ;; esac; done
    if [ -n "$filter" ]; then view "$n" | jq -r "$filter"; else view "$n"; fi ;;
  "issue edit")
    n=$3; shift 3
    while [ $# -gt 0 ]; do
      case $1 in
        --add-label) grep -qxF -- "$2" "$P/labels-$n" 2>/dev/null || echo "$2" >>"$P/labels-$n"; shift ;;
        --remove-label) { grep -vxF -- "$2" "$P/labels-$n" 2>/dev/null || true; } >"$P/labels-$n.tmp"; mv "$P/labels-$n.tmp" "$P/labels-$n"; shift ;;
      esac
      shift
    done ;;
  "issue comment")
    n=$3; body=""; shift 3
    while [ $# -gt 0 ]; do case $1 in --body-file) if [ "$2" = - ]; then body=$(cat); else body=$(cat "$2"); fi; shift ;; --body|-b) body=$2; shift ;; esac; shift; done
    k=$(( $(cat "$P/count-$n" 2>/dev/null || echo 0) + 1 )); echo "$k" >"$P/count-$n"
    printf '%s\n' "$body" >"$P/posted-$n-$k"; printf '%s\n' "$body" >>"$P/posted-$n" ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent, the technical specifier only. DQ_MODE=ask: it asks a dependency question, unless issue.md holds the
# owner's answer "use console", when it plans the alternative and lists the earlier questions.md in delete.txt.
# DQ_MODE=nothing: it writes nothing. Every run of the technical specifier is counted in $P/techspec-<issue>.
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
issue=$(grep -oE 'issue-[0-9]+' <<<"$change" | head -1); issue=${issue#issue-}
case "$prompt" in
  *"## Technical specifier"*)
    echo x >>"$P/techspec-$issue"
    if [ "${DQ_MODE:-}" = ask ]; then
      if grep -q 'use console' "$change/issue.md" 2>/dev/null; then
        printf -- '- TS-CART-006 (FR-CART-006): removals logged with console.log, one fixed line format.\n' >docs/specifications/cart/technical.md
        printf '%s\n' "$change/questions.md" >"$change/delete.txt"
      else
        printf '1. Add `pino` 9.1.0 (run time) for FR-CART-006? Alternative: `console` with a fixed format. Recommendation: console.\n' >"$change/questions.md"
      fi
    fi ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/src"; cd "$R"
G init -q -b main; echo base >src/base.txt
G add -A; G commit -q -m init
G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
project_tests() { local t; for t in src/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done; }
EOF
G add -A; G commit -q -m factory; G push -q origin main

# at_techspec <issue>: the work branch of a change whose specifications and test cases are written; it is at techspec.
at_techspec() {
  local n=$1 C="docs/changes/2026-12-28-1200-issue-$1-log-the-removals"
  G switch -q -c "ai-dev/issue-$n" main
  mkdir -p "$C" docs/specifications/cart
  printf '{"issue": %s, "stage": "techspec", "round": 0}\n' "$n" >"$C/state.json"
  printf '| TC-001 | FR-CART-006 | unit | Given a cart, When remove, Then one log line |\n' >"$C/testcases.md"
  printf '| FR-CART-006 | Every removal from the cart is logged as a structured line. |\n' >docs/specifications/cart/functional.md
  G add -A; G commit -q -m "state of #$n"; G push -q origin "ai-dev/issue-$n"; G switch -q main; G branch -q -D "ai-dev/issue-$n"
  echo "factory:techspec" >"$P/labels-$n"
}
# run_factory <issue> <DQ_MODE> [env...]: one local run up to the end of techspec; its status in RC, its log in LOG.
RC=0 LOG=""
run_factory() {
  local n=$1 mode=$2; shift 2
  LOG=$WORK/run-$n-$RANDOM.log; RC=0
  env DQ_MODE="$mode" FACTORY_LOG_DIR="$WORK/logs/$n" FACTORY_SECURITY=0 "$@" \
    .factory/core/bin/factory run "$n" --until techspec >"$LOG" 2>&1 </dev/null || RC=$?
  git reset -q --hard; git clean -fdq; G switch -q main 2>/dev/null || true
}
# answer <issue> <author> <text>: a comment on the issue
answer() {
  local f=$P/thread-$1.json; [ -s "$f" ] || echo '[]' >"$f"
  jq --arg a "$2" --arg b "$3" '. + [{author: {login: $a}, createdAt: "2026-12-28T13:00:00Z", body: $b}]' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
}
stops() { local n; n=$(grep -c "<!-- factory-stop .*\"reason\":\"$2\"" "$P/posted-$1" 2>/dev/null) || true; echo "${n:-0}"; } # stops <issue> <reason>
on_branch() { git fetch -q origin; git ls-tree -r --name-only "origin/ai-dev/issue-$1" | grep -qE "$2"; } # on_branch <issue> <regex>
branch_stage() { git fetch -q origin; git show "origin/ai-dev/issue-$1:$(git ls-tree -r --name-only "origin/ai-dev/issue-$1" | grep -E "issue-$1-.*/state.json$" | head -1)" | jq -r .stage; }
labelled() { grep -qxF "$2" "$P/labels-$1" 2>/dev/null; } # labelled <issue> <label>
techspec_runs() { if [ -f "$P/techspec-$1" ]; then wc -l <"$P/techspec-$1" | tr -d ' '; else echo 0; fi; }

echo "the factory: a dependency question stops the run at techspec"
I=$(fresh_issue); at_techspec "$I"
run_factory "$I" ask
check "TC-002 the run ends without error" test "$RC" = 0
check "TC-002 it stops for the owner with reason questions" test "$(stops "$I" questions)" = 1
check "TC-002 the stop names the techspec stage" grep -q '"reason":"questions","stage":"techspec"' "$P/posted-$I"
check "TC-002 the question is posted on the issue" grep -q 'Add `pino` 9.1.0' "$P/posted-$I"
check "TC-002 it is not a gate failure: no technical specification is required" test "$(stops "$I" gate)" = 0
check "TC-002 the issue is labelled factory:needs-input" labelled "$I" factory:needs-input
check "TC-002 the change stays at techspec" test "$(branch_stage "$I")" = techspec
check "TC-002 questions.md is on the work branch" on_branch "$I" "issue-$I-.*/questions\.md$"

echo "the factory: a techspec that writes neither questions nor a technical specification"
I2=$(fresh_issue); at_techspec "$I2"
run_factory "$I2" nothing
check "TC-002 a folder with neither fails the techspec gate" test "$(stops "$I2" gate)" = 1
check "TC-002 and is no question for the owner" test "$(stops "$I2" questions)" = 0

echo "the factory: the owner's answer resumes techspec"
answer "$I" owner "use console"
run_factory "$I" ask FACTORY_EVENT=issue_comment
check "TC-014 the owner's comment resumes the run" test "$RC" = 0
check "TC-014 the technical specifier runs again" test "$(techspec_runs "$I")" = 2
check "TC-014 the run does not stop again on the answered question" test "$(stops "$I" questions)" = 1
check "TC-014 the change moves past techspec" nope test "$(branch_stage "$I")" = techspec
check "TC-014 the earlier questions.md is removed from the work branch" nope on_branch "$I" "issue-$I-.*/questions\.md$"
check "TC-014 the technical specification is on the work branch" on_branch "$I" '^docs/specifications/cart/technical\.md$'
check "TC-014 the label factory:needs-input is removed" nope labelled "$I" factory:needs-input

echo "the factory: a comment by an untrusted author answers nothing"
I3=$(fresh_issue); at_techspec "$I3"
run_factory "$I3" ask
answer "$I3" stranger "use console"
run_factory "$I3" ask FACTORY_EVENT=issue_comment
check "TC-014 the untrusted comment is not the answer: techspec asks again" test "$(stops "$I3" questions)" = 2
check "TC-014 and the change stays at techspec" test "$(branch_stage "$I3")" = techspec

echo "the path guard: dependency manifests are never a stage's"
MANIFESTS=(package.json package-lock.json yarn.lock sub/package.json)
p=""
G switch -q main
for m in "${MANIFESTS[@]}"; do mkdir -p "$(dirname "$m")"; echo '{}' >"$m"; done
G add -A; G commit -q -m manifests
out=$(
  set +e
  FACTORY_BIN=$R/.factory/core/bin
  # shellcheck source=../core/bin/lib.sh
  source "$FACTORY_BIN/lib.sh"
  load_config
  CHANGE_DIR=docs/changes/2026-12-28-1200-issue-0-guard; mkdir -p "$CHANGE_DIR"
  rules=$(tools_for docs)
  IFS=, read -ra list <<<"$rules"
  for m in "${MANIFESTS[@]}"; do
    for rule in "${list[@]}"; do
      case $rule in Edit\(*\)) rule=${rule#Edit(}; rule=${rule%)} ;; *) continue ;; esac
      # shellcheck disable=SC2053 # the rule is a glob, matched as the factory matches it (apply_deletions)
      [[ $m == $rule ]] && echo "the techspec stage's rule Edit($rule) covers $m"
    done
    is_sensitive "$m" || echo "$m is not a sensitive path"
  done
  printf '%s\n' "${MANIFESTS[@]}" >"$CHANGE_DIR/delete.txt"
  apply_deletions "$rules" 2>/dev/null
  for m in "${MANIFESTS[@]}"; do [ -f "$m" ] || echo "a delete.txt of the techspec stage deleted $m"; done
)
p+=$out
git reset -q --hard; git clean -fdq
expect "TC-007 package.json, package-lock.json, yarn.lock and sub/package.json are outside the techspec stage's editable paths, sensitive, and never deleted through its delete.txt" "$p"

echo
echo "dependency-question: $PASS passed, $FAILS failed"
[ "$FAILS" -eq 0 ]
