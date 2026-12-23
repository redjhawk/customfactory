#!/usr/bin/env bash
# A factory run's log is grouped by stage (#86): one `::group::<stage> · attempt <a> · round <r>` per stage attempt in
# GitHub Actions, a `=== <name> ===` header locally. Offline: stub `gh` and `claude`, a bare repository as the origin.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME
# These tests choose GitHub Actions or not per run; the runner of the tests may be GitHub Actions itself.
unset -v GITHUB_ACTIONS GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=${LG_WORK:-$(mktemp -d)}; [ -n "${LG_WORK:-}" ] || trap 'rm -rf "$WORK"' EXIT; mkdir -p "$WORK"
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
nope() { ! "$@"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export FACTORY_CHECKS_GRACE=0 FACTORY_CHECKS_POLL=0
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# ---- stubs (the harness of tests/e2e.test.sh) ----
BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; LGDIR=$WORK/counters; mkdir -p "$LGDIR"; export GHLOG LGDIR
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHLOG"
case "$1 $2" in
  "repo view") if [[ " $* " == *visibility* ]]; then echo "owner/repo PUBLIC"; else echo owner/repo; fi ;;
  "secret list") printf 'FACTORY_TOKEN\nCLAUDE_CODE_OAUTH_TOKEN\n' ;;
  "issue view")
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      echo '{"number":7,"title":"Add items to the cart","body":"As a shopper I want to add items.","author":{"login":"owner"},"comments":[]}'
    elif [[ " $* " == *" title "* ]]; then echo "Add items to the cart"
    elif [[ " $* " == *" state "* ]]; then echo OPEN
    elif [[ " $* " == *" labels "* ]]; then cat "$GHLOG.labels" 2>/dev/null || true; fi ;;
  "issue comment") cat >>"$GHLOG" ;;
  "pr list") ;;
  "pr create") echo "https://github.com/owner/repo/pull/12" ;;
  "pr view") echo OPEN ;;
  "pr checks")
    # mode checks: the first call reports a failed lint job, the next ones pass
    if [ "$(cat "$GHLOG.mode" 2>/dev/null)" = checks ] && [ ! -e "$GHLOG.checked" ]; then
      touch "$GHLOG.checked"
      echo '[{"name":"lint","bucket":"fail","link":"https://github.com/owner/repo/actions/runs/5/job/77"}]'
    else echo '[{"name":"lint","bucket":"pass","link":""}]'; fi ;;
  "api repos/owner/repo/actions/jobs/77/logs") printf '2026-11-28T10:00:01.0000000Z src/cart.txt:1: trailing whitespace\n' ;;
  "pr merge"|"pr comment"|"api repos/owner/repo/pulls/12/reviews"|"label create"|"issue edit") cat >/dev/null 2>&1 || true ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent: finds its stage in the prompt and writes what the stage produces. LG_MODE (words) shapes its runs:
#   retry      spec and tests write nothing on their first attempt (their gate fails once)
#   rounds     implement fails its first attempt each time the stage runs; the first triage blocks (code)
#   implfail   implement never passes
#   nowrite    the first standards reviewer writes no findings file
#   questions, blocked, crash   the spec stage asks questions, reports a block, or exits non-zero
# LG_MARKERS: the agent's answer carries a refused tool call AGENT-MARKER-<stage>-<attempt>, which the factory prints.
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
out=$(sed -n 's/^- Write your \(findings\|decisions\|report\|summary\) to \(.*\)$/\2/p' <<<"$prompt" | head -1)
issue=$(grep -oE 'issue-[0-9]+' <<<"$change" | head -1)
has() { [[ " ${LG_MODE:-} " == *" $1 "* ]]; }
count() { local f="$LGDIR/$issue.$1" n; n=$(cat "$f" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
denials='[]'
marker() { [ -z "${LG_MARKERS:-}" ] || denials="[{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"AGENT-MARKER-$1-$2\"}}]"; }
case "$prompt" in
  *"## Functional specifier"*)
    if has crash; then echo "the agent crashed"; exit 1; fi
    if has blocked; then printf 'Category: dependency\nThe cart needs decimal.js 10, which is not in the repository.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    n=$(count spec)
    if ! { has retry && [ "$n" = 1 ]; }; then
      mkdir -p docs/specifications/cart
      printf '# Cart\n\n| FR-CART-001 | The shopper adds an item; the cart shows it. |\n' >docs/specifications/cart/functional.md
      echo "**Cart**: the items a shopper chose." >docs/GLOSSARY.md
      if has questions; then printf '1. Which currency does the cart show?\n' >"$change/questions.md"; fi
    fi ;;
  *"## Use-case writer"*) mkdir -p docs/use-cases/cart; echo "UC-CART-001 covers FR-CART-001" >docs/use-cases/cart/UC-CART-001-add.md ;;
  *"## Test designer"*) printf '| TC-001 | FR-CART-001 | unit | Given an empty cart, When add, Then 1 item |\n' >"$change/testcases.md" ;;
  *"## Technical specifier"*) echo "technical" >docs/specifications/cart/technical.md ;;
  *"## Test author"*)
    n=$(count tests); marker tests "$n"
    if ! { has retry && [ "$n" = 1 ]; }; then printf '# TC-001 the cart shows the added item\ngrep -q implemented src/cart.txt\n' >src/cart.test.sh; fi ;;
  *"## Developer"*)
    n=$(count implement); marker implement "$n"
    if has implfail || { has rounds && [ $((n % 2)) = 1 ]; }; then echo broken >src/cart.txt; else echo implemented >src/cart.txt; fi ;;
  *"spec axis"*) echo '[]' >"$out" ;;
  *"standards axis"*)
    if has nowrite && [ "$(count nowrite)" = 1 ]; then echo '{"result":"The write was refused.","permission_denials":[]}'; exit 0; fi
    echo '[{"file":"src/cart.txt","line":1,"category":"nit","body":"name it better"}]' >"$out" ;;
  *"## Review triage"*)
    review=$(sed -n 's/^- Review to triage: //p' <<<"$prompt" | head -1)
    if has rounds && [ "$(count triage)" = 1 ]; then
      jq '[.[] | {id, blocking: true, fix: "code", reason: "the name hides what it holds"}]' "$review" >"$out"
    else
      jq '[.[] | {id, blocking: false, reason: "style", followup: "note", title: "", todo: "rename it"}]' "$review" >"$out"
    fi ;;
esac
printf '{"result":"done","permission_denials":%s}\n' "$denials"
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

# ---- repository ----
git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/src"; cd "$R"
G init -q -b main; echo base >src/base.txt
G add -A; G commit -q -m init
G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
FACTORY_REQUIRED_TOOLS=()
project_tests() { local t; for t in src/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done; }
EOF
mkdir -p .factory/local
cat >.factory/local/hooks.sh <<'EOF'
hook_before_tests() { [ -z "${LG_MARKERS:-}" ] || echo "HOOK-MARKER-tests"; }
hook_before_implement() { [ -z "${LG_MARKERS:-}" ] || echo "HOOK-MARKER-implement"; }
EOF
cat >.factory/local/gates.sh <<'EOF'
# LG_GATE_ONCE: the red gate fails once, printing GATE-MARKER as its reason.
local_gate_red() {
  { [ -n "${LG_GATE_ONCE:-}" ] && [ ! -e "$LG_GATE_ONCE" ]; } || return 0
  touch "$LG_GATE_ONCE"; echo GATE-MARKER; return 1
}
EOF
G add -A; G commit -q -m factory; G push -q origin main

# ---- helpers ----
# run_factory <issue> <GITHUB_ACTIONS value, or - for unset> [factory arguments]: the log goes to $WORK/run-<issue>[-<k>].log
# (LOG), the exit status to RC. MODE and EXTRA_ENV go to the run's environment.
MODE="" EXTRA_ENV=() RC=0 LOG=""
run_factory() {
  local n=$1 gha=$2; shift 2
  local -a env=(LG_MODE="$MODE" FACTORY_LOG_DIR="$WORK/logs/$n" FACTORY_SECURITY=0 ${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"})
  [ "$gha" = - ] || env+=(GITHUB_ACTIONS="$gha")
  LOG=$WORK/run-$n.log; [ ! -e "$LOG" ] || LOG=$WORK/run-$n-$RANDOM.log
  RC=0
  env -u GITHUB_ACTIONS "${env[@]}" .factory/core/bin/factory run "$n" "$@" >"$LOG" 2>&1 || RC=$?
  # A run that stops mid-stage leaves its work uncommitted: the next one starts clean.
  git reset -q --hard; git clean -fdq
}
# groups <log>: the names of its groups, in order
groups() { sed -n 's/^::group:://p' "$1"; }
# groups_are <log> <name>...: exactly these groups, in this order
groups_are() { local log=$1; shift; [ "$(groups "$log")" = "$(printf '%s\n' "$@")" ]; }
# well_formed <log>: every ::group:: is closed by an ::endgroup::, groups never nest, no ::endgroup:: without a group
well_formed() {
  awk 'BEGIN {bad = 0} /^::group::/ {if (open) bad = 1; open = 1; next} /^::endgroup::$/ {if (!open) bad = 1; open = 0} END {exit (bad || open)}' "$1"
}
# group_body <log> <name>: the lines between ::group::<name> and the end of that group
group_body() { awk -v g="::group::$2" '$0 == g {on = 1; next} on && (/^::endgroup::$/ || /^::group::/) {on = 0} on' "$1"; }
# in_group <log> <name> <regex>
in_group() { group_body "$1" "$2" | grep -qE -- "$3"; }
# only_in_group <log> <name> <regex>: the regex matches inside that group, and on no other line of the log
only_in_group() { local inside all; inside=$(group_body "$1" "$2" | grep -cE -- "$3" || true); all=$(grep -cE -- "$3" "$1" || true); [ "$inside" -gt 0 ] && [ "$inside" = "$all" ]; }
# last_in_group <log> <name> <regex>: the last non-blank line of that group matches the regex
last_in_group() { group_body "$1" "$2" | grep -v '^[[:space:]]*$' | tail -1 | grep -qE -- "$3"; }
# group_lacks <log> <name> <regex>: the group exists and no line of it matches
group_lacks() { grep -qxF "::group::$2" "$1" && ! group_body "$1" "$2" | grep -qE -- "$3"; }
# stage_groups_are <log> <stage> <name>...: the groups of that stage are exactly these, in order
stage_groups_are() { local log=$1 stage=$2; shift 2; [ "$(groups "$log" | grep -E "^$stage " || true)" = "$(printf '%s\n' "$@")" ]; }
# next_group_is <log> <name> <next name>: the group that follows the (first) group <name>
next_group_is() { [ "$(groups "$1" | grep -A1 -xF -- "$2" | sed -n 2p)" = "$3" ]; }
# group_count <log> <regex on the name>
group_count() { groups "$1" | grep -cE -- "$2" || true; }
count_is() { [ "$1" = "$2" ]; }
# outside_has <log> <regex>: the regex matches a line outside any group (with GITHUB_ACTIONS=true, groups exist)
outside_has() { grep -q '^::group::' "$1" && awk '/^::group::/ {on = 1; next} /^::endgroup::$/ {on = 0; next} !on' "$1" | grep -qE -- "$2"; }
# after_last_group <log> <regex>: the regex matches a line after the last ::endgroup:: of the log
after_last_group() { awk '/^::endgroup::$/ {after = 1; next} /^::group::/ {after = 0; next} after' "$1" | grep -qE -- "$2"; }
# before_first_group <log> <regex>
before_first_group() { grep -q '^::group::' "$1" && awk '/^::group::/ {exit} 1' "$1" | grep -qE -- "$2"; }
no_markers() { ! grep -qE '::(group|endgroup)::' "$1"; }
no_headers() { ! grep -qE '^=== .* ===$' "$1"; }
headers() { grep -xE '=== .* ===' "$1"; }
headers_are() { local log=$1; shift; [ "$(headers "$log")" = "$(printf '%s\n' "$@")" ]; }
# normalized <log>: the log without group markers, headers and blank lines, and without what differs between two runs
# of the same scenario on two issues (time, issue number, dates, commit ids).
normalized() {
  grep -vxE '::group::.*|::endgroup::|=== .* ===|[[:space:]]*' "$1" |
    sed -E "s/\[factory [0-9]{2}:[0-9]{2}:[0-9]{2}\]/[factory]/; s/[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{4}/DATE/g; s/\b($ISSUE_GHA|$ISSUE_LOCAL)\b/N/g; s/\b[0-9a-f]{7,40}\b/HASH/g"
}

# ---- TC-001 ----
echo "a run from spec to techspec"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true --until techspec; L=$LOG
check "TC-001 the run ends without error" test "$RC" = 0
check "TC-001 four groups, in order: spec, usecases, testcases, techspec, each attempt 1, round 1" \
  groups_are "$L" 'spec · attempt 1 · round 1' 'usecases · attempt 1 · round 1' 'testcases · attempt 1 · round 1' 'techspec · attempt 1 · round 1'
check "TC-001 every group is closed, and groups never nest" well_formed "$L"
check "TC-001 the separator is a space, a middle dot (U+00B7) and a space" env LC_ALL=C grep -qx $'::group::spec \xc2\xb7 attempt 1 \xc2\xb7 round 1' "$L"

# ---- TC-002 ----
echo "a stage that fails its gate once"
MODE=retry; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true --until tests; L=$LOG
check "TC-002 the run ends without error" test "$RC" = 0
check "TC-002 two tests groups, attempt 1 then attempt 2, and no third" \
  stage_groups_are "$L" tests 'tests · attempt 1 · round 1' 'tests · attempt 2 · round 1'
check "TC-002 the gate failure is the last line of the first tests group" \
  last_in_group "$L" 'tests · attempt 1 · round 1' 'attempt 1 of tests failed gate_red'
check "TC-002 the gate failure is not printed after the group closes" only_in_group "$L" 'tests · attempt 1 · round 1' 'attempt 1 of tests failed'
check "TC-002 the second tests group holds its agent" in_group "$L" 'tests · attempt 2 · round 1' 'agent tests'
check "TC-002 the second tests group holds no gate failure" group_lacks "$L" 'tests · attempt 2 · round 1' 'failed'
check "TC-002 a specification stage too: two spec groups, attempt 1 then attempt 2" \
  stage_groups_are "$L" spec 'spec · attempt 1 · round 1' 'spec · attempt 2 · round 1'
check "TC-002 a specification stage too: its gate failure ends its first group" \
  last_in_group "$L" 'spec · attempt 1 · round 1' 'attempt 1 of spec failed gate_spec'
check "TC-002 every group is closed" well_formed "$L"

# ---- TC-003, TC-004 ----
echo "implement retried in two rounds, after a blocking triage"
MODE=rounds; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true; L=$LOG
check "TC-003 the run ends without error" test "$RC" = 0
check "TC-003 implement attempts restart at 1 in each round" stage_groups_are "$L" implement \
  'implement · attempt 1 · round 1' 'implement · attempt 2 · round 1' 'implement · attempt 1 · round 2' 'implement · attempt 2 · round 2'
check "TC-004 round 1 up to the first triage, round 2 after it" groups_are "$L" \
  'spec · attempt 1 · round 1' 'usecases · attempt 1 · round 1' 'testcases · attempt 1 · round 1' 'techspec · attempt 1 · round 1' \
  'tests · attempt 1 · round 1' 'implement · attempt 1 · round 1' 'implement · attempt 2 · round 1' 'pr · attempt 1 · round 1' \
  'review · attempt 1 · round 1' 'triage · attempt 1 · round 1' \
  'implement · attempt 1 · round 2' 'implement · attempt 2 · round 2' 'pr · attempt 1 · round 2' \
  'review · attempt 1 · round 2' 'triage · attempt 1 · round 2' 'merge · attempt 1 · round 2'
check "TC-004 the first triage is followed by implement in round 2" \
  next_group_is "$L" 'triage · attempt 1 · round 1' 'implement · attempt 1 · round 2'
check "TC-004 every group is closed" well_formed "$L"

echo "the pull request's checks fail once, and a reviewer writes no findings file"
MODE=nowrite; EXTRA_ENV=(FACTORY_MAX_ATTEMPTS=3); echo checks >"$GHLOG.mode"; rm -f "$GHLOG.checked"
I=$(fresh_issue)
run_factory "$I" true; L=$LOG
rm -f "$GHLOG.mode" "$GHLOG.checked"
check "TC-004 the run ends without error" test "$RC" = 0
check "TC-004 after failed checks, implement runs in round 2" \
  next_group_is "$L" 'merge · attempt 1 · round 1' 'implement · attempt 1 · round 2'
check "TC-004 a reviewer run again adds no group: one review group in round 1" \
  count_is "$(group_count "$L" '^review · attempt [0-9]+ · round 1$')" 1
check "TC-004 and that group is attempt 1" grep -qx '::group::review · attempt 1 · round 1' "$L"
check "TC-004 the reviewer's second run is inside the review group" only_in_group "$L" 'review · attempt 1 · round 1' 'review-standards wrote no JSON array'
check "TC-004 every group is closed" well_formed "$L"

echo "a run resumed at the review of round 2"
I=$(fresh_issue)
G switch -q -c "ai-dev/issue-$I" main
C=docs/changes/2026-12-01-1200-issue-$I-add-items-to-the-cart; mkdir -p "$C" src
echo "{\"issue\": $I, \"stage\": \"review\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}" >"$C/state.json"
printf '| TC-001 | FR-CART-001 | x |\n' >"$C/testcases.md"; echo implemented >src/cart.txt
G add -A; G commit -q -m "state at the review of round 2"; G push -q origin "ai-dev/issue-$I"; G switch -q main; G branch -q -D "ai-dev/issue-$I"
MODE=""; EXTRA_ENV=()
run_factory "$I" true; L=$LOG
check "TC-004 the resumed run ends without error" test "$RC" = 0
check "TC-004 a run resumed in round 2 starts at round 2" groups_are "$L" \
  'review · attempt 1 · round 2' 'triage · attempt 1 · round 2' 'merge · attempt 1 · round 2'

# ---- TC-003 corner, TC-006, TC-008, TC-009 (d) ----
echo "implement fails its last attempt (GitHub Actions, then local)"
MODE=implfail; EXTRA_ENV=(FACTORY_MAX_ATTEMPTS=2)
ISSUE_GHA=$(fresh_issue) ISSUE_LOCAL=$(fresh_issue)
run_factory "$ISSUE_GHA" true; L=$LOG; RC66=$RC
run_factory "$ISSUE_LOCAL" -; LL=$LOG; RC67=$RC
check "TC-003 at the attempt limit, as many implement groups and no more" stage_groups_are "$L" implement \
  'implement · attempt 1 · round 1' 'implement · attempt 2 · round 1'
check "TC-006 the start of the run precedes the first group" before_first_group "$L" "issue #$ISSUE_GHA, branch ai-dev/issue-$ISSUE_GHA"
check "TC-006 the stop line comes after the last group closes" after_last_group "$L" 'stopped: needs-input \(gate\)'
check "TC-006 as many ::group:: as ::endgroup::" count_is "$(grep -c '^::group::' "$L" || true)" "$(grep -cx '::endgroup::' "$L" || true)"
check "TC-006 every group is closed, and groups never nest" well_formed "$L"
normalized "$L" >"$WORK/gha.norm"; normalized "$LL" >"$WORK/local.norm"
check "TC-006 the run printed groups" grep -q '^::group::' "$L"
check "TC-006 nothing is lost: without the markers, the same lines as the local run" cmp -s "$WORK/gha.norm" "$WORK/local.norm"
check "TC-009 a gate failing its last attempt: the run's exit status is still 0" test "$RC66" = 0
check "TC-008 the local run prints a header per stage attempt, in order" headers_are "$LL" \
  '=== spec · attempt 1 · round 1 ===' '=== usecases · attempt 1 · round 1 ===' '=== testcases · attempt 1 · round 1 ===' \
  '=== techspec · attempt 1 · round 1 ===' '=== tests · attempt 1 · round 1 ===' \
  '=== implement · attempt 1 · round 1 ===' '=== implement · attempt 2 · round 1 ==='
check "TC-008 the local run prints no group marker" no_markers "$LL"
check "TC-008 the local run's exit status is unchanged" test "$RC67" = 0

echo "GITHUB_ACTIONS set to another value than true"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" false --until spec; L=$LOG
check "TC-008 GITHUB_ACTIONS=false: a header on its own line" grep -qx '=== spec · attempt 1 · round 1 ===' "$L"
check "TC-008 GITHUB_ACTIONS=false: no group marker" no_markers "$L"
I=$(fresh_issue)
run_factory "$I" "" --until spec; L=$LOG
check "TC-008 GITHUB_ACTIONS empty: a header on its own line" grep -qx '=== spec · attempt 1 · round 1 ===' "$L"
check "TC-008 GITHUB_ACTIONS empty: no group marker" no_markers "$L"

# ---- TC-007, TC-011 corner ----
echo "a small change (label factory:small)"
echo factory:small >"$GHLOG.labels"; MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true; L=$LOG
rm -f "$GHLOG.labels"
check "TC-007 the run ends without error" test "$RC" = 0
check "TC-007 no group for usecases, techspec, verify or split" count_is "$(group_count "$L" '^(usecases|techspec|verify|split) ')" 0
check "TC-007 the neighbouring stages keep their groups, in order (pr and merge as attempt 1)" groups_are "$L" \
  'spec · attempt 1 · round 1' 'testcases · attempt 1 · round 1' 'tests · attempt 1 · round 1' 'implement · attempt 1 · round 1' \
  'pr · attempt 1 · round 1' 'review · attempt 1 · round 1' 'triage · attempt 1 · round 1' 'merge · attempt 1 · round 1'
check "TC-007 the line saying the stages are skipped is outside any group" outside_has "$L" 'is labelled factory:small: no use cases'
check "TC-007 every group is closed" well_formed "$L"

# ---- TC-009 ----
echo "stops inside a stage"
EXTRA_ENV=()
MODE=questions; I=$(fresh_issue); run_factory "$I" true; L=$LOG
check "TC-009 questions: the stop line comes after the spec group closes" after_last_group "$L" 'stopped: needs-input \(questions\)'
check "TC-009 questions: the spec group was opened" grep -qx '::group::spec · attempt 1 · round 1' "$L"
check "TC-009 questions: exit status 0, as before" test "$RC" = 0
check "TC-009 questions: every group is closed" well_formed "$L"
MODE=blocked; I=$(fresh_issue); run_factory "$I" true; L=$LOG
check "TC-009 a blocked report: the stop line comes after the spec group closes" after_last_group "$L" 'stopped: needs-human \(dependency\)'
check "TC-009 a blocked report: exit status 0, as before" test "$RC" = 0
check "TC-009 a blocked report: every group is closed" well_formed "$L"
MODE=crash; I=$(fresh_issue); run_factory "$I" true; L=$LOG
check "TC-009 an agent crash: the error line comes after the spec group closes" after_last_group "$L" 'ERROR: agent spec failed'
check "TC-009 an agent crash: the spec group was opened" grep -qx '::group::spec · attempt 1 · round 1' "$L"
check "TC-009 an agent crash: a non-zero exit status, as before" test "$RC" != 0
check "TC-009 an agent crash: the log never ends with an open group" well_formed "$L"
MODE=""

# ---- TC-010 ----
echo "an unknown stage in state.json"
ISSUE_GHA_UNKNOWN=$(fresh_issue) ISSUE_LOCAL_UNKNOWN=$(fresh_issue)
for n in "$ISSUE_GHA_UNKNOWN" "$ISSUE_LOCAL_UNKNOWN"; do
  G switch -q -c "ai-dev/issue-$n" main
  mkdir -p "docs/changes/2026-01-01-0000-issue-$n-x"; echo "{\"issue\": $n, \"stage\": \"nonsense\", \"round\": 0}" >"docs/changes/2026-01-01-0000-issue-$n-x/state.json"
  G add -A; G commit -q -m "state from elsewhere"; G push -q origin "ai-dev/issue-$n"; G switch -q main; G branch -q -D "ai-dev/issue-$n"
done
run_factory "$ISSUE_GHA_UNKNOWN" true; L=$LOG
check "TC-010 the run fails" test "$RC" != 0
check "TC-010 no group is opened or closed" no_markers "$L"
check "TC-010 the stop line names the unknown stage" grep -q "records the stage 'nonsense', which this version of the factory does not have" "$L"
run_factory "$ISSUE_LOCAL_UNKNOWN" -; L=$LOG
check "TC-010 local: no header" no_headers "$L"
check "TC-010 local: the stop line names the unknown stage" grep -q "records the stage 'nonsense'" "$L"

# ---- TC-011 ----
echo "a resumed run"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true --until usecases
run_factory "$I" true --until techspec; L=$LOG
check "TC-011 the resumed run ends without error" test "$RC" = 0
check "TC-011 its groups start at the stage it resumes" groups_are "$L" 'testcases · attempt 1 · round 1' 'techspec · attempt 1 · round 1'

# ---- TC-005 ----
echo "preparation, hooks, agent output and gate inside the group"
I=$(fresh_issue)
MODE=""; EXTRA_ENV=(LG_MARKERS=1 LG_GATE_ONCE="$WORK/gate-$I")
run_factory "$I" true --until tests; L=$LOG
check "TC-005 the before hook prints inside the first tests group only" only_in_group "$L" 'tests · attempt 1 · round 1' '^HOOK-MARKER-tests$'
check "TC-005 the agent's output is inside its attempt's group" only_in_group "$L" 'tests · attempt 1 · round 1' 'AGENT-MARKER-tests-1'
check "TC-005 the second agent's output is inside the second attempt's group" only_in_group "$L" 'tests · attempt 2 · round 1' 'AGENT-MARKER-tests-2'
check "TC-005 the gate's output is inside the group of the attempt it failed" only_in_group "$L" 'tests · attempt 1 · round 1' 'GATE-MARKER'
check "TC-005 every group is closed" well_formed "$L"
# The base branch moves: the implement stage merges it before its agent.
G switch -q main; echo moved >src/other.txt; G add -A; G commit -q -m "base moves"; G push -q origin main
EXTRA_ENV=(LG_MARKERS=1)
run_factory "$I" true --until implement; L=$LOG
check "TC-005 the merge of the base branch is inside the implement group" only_in_group "$L" 'implement · attempt 1 · round 1' 'implement stage: merged main'
check "TC-005 the implement hook is inside the implement group" only_in_group "$L" 'implement · attempt 1 · round 1' '^HOOK-MARKER-implement$'
check "TC-005 the developer's output is inside the implement group" only_in_group "$L" 'implement · attempt 1 · round 1' 'AGENT-MARKER-implement-1'
check "TC-005 every group is closed" well_formed "$L"
EXTRA_ENV=()

# ---- TC-012 ----
echo "documentation and changelog"
cd "$ROOT"
for f in core/docs/WORKFLOW.md docs/OPERATING.md; do
  check "TC-012 $f gives the group name format" grep -qF '<stage> · attempt <a> · round <r>' "$f"
  check "TC-012 $f speaks of the log's groups" grep -qiE 'collapsible group|groups?' "$f"
done
# The log groups shipped in 0.9.0; later releases add their own sections above it.
awk '/^## 0\.9\.0 /{on=1; next} /^## /{on=0} on' CHANGELOG.md >"$WORK/changelog-090.md"
check "TC-012 the changelog has a 0.9.0 section" grep -q '^## 0\.9\.0 ' CHANGELOG.md
check "TC-012 the changelog's 0.9.0 section mentions the stage groups of the log" grep -qiE 'group.*stage|stage.*group' "$WORK/changelog-090.md"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
