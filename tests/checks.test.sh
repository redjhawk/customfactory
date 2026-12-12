#!/usr/bin/env bash
# The checks gate of the merge stage (#79): pull request checks that were cancelled, stopped by the account's usage
# limit, or whose log cannot be read never return the change to implementation; a real failure still does.
# Each scenario runs the real factory on a change already at the merge stage (--until merge), against a stub `gh`
# that serves checks, job logs and re-runs from a scenario folder. Offline: no GitHub, no Claude.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
nope() { ! "$@"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export FACTORY_CHECKS_GRACE=0 FACTORY_CHECKS_POLL=0
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com
# A run link comes only from the scenario that sets it (the tests themselves may run in GitHub Actions).
unset -v GITHUB_RUN_ID

# ---- stubs ----
# The scenario folder $SC holds:
#   checks.<k>    the JSON answer to the k-th `gh pr checks` call (the last one repeats)
#   log.<job>     the log of a job; logfail.<job> makes its fetch fail
#   refuse.<run>  makes `gh run rerun <run>` fail with this text
BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; SC=$WORK/sc; export GHLOG SC
for t in bwrap socat claude; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHLOG"
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "issue view")
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      echo '{"number":7,"title":"Add items to the cart","body":"As a shopper I want to add items.","author":{"login":"owner"},"comments":[]}'
    elif [[ " $* " == *" title "* ]]; then echo "Add items to the cart"
    elif [[ " $* " == *" labels "* ]]; then cat "$GHLOG.labels" 2>/dev/null || true; fi ;;
  "issue comment") cat >>"$GHLOG" ;;
  "pr view") if [[ " $* " == *headRefOid* ]]; then git rev-parse HEAD; else echo OPEN; fi ;;
  "pr checks")
    n=$(( $(cat "$SC/n" 2>/dev/null || echo 0) + 1 )); echo "$n" >"$SC/n"
    while [ "$n" -gt 1 ] && [ ! -e "$SC/checks.$n" ]; do n=$((n - 1)); done
    cat "$SC/checks.$n" 2>/dev/null || echo '[]' ;;
  "api repos/owner/repo/actions/jobs/"*)
    job=${2#repos/owner/repo/actions/jobs/}; job=${job%%/*}
    if [ -e "$SC/logfail.$job" ]; then echo "HTTP 404: Not Found" >&2; exit 1; fi
    cat "$SC/log.$job" 2>/dev/null || true ;;
  "run rerun")
    if [ -e "$SC/refuse.$3" ]; then cat "$SC/refuse.$3" >&2; exit 1; fi ;;
  *) cat >/dev/null 2>&1 || true ;;
esac
exit 0
EOF
chmod +x "$BIN/gh"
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
project_tests() { :; }
EOF
G add -A; G commit -q -m factory; G push -q origin main

# ---- scenario helpers ----
LIMIT_MSG="You've hit your 5-hour limit · resets 4:40pm (UTC)"
LIMIT_LOG=$(printf 'Run evals\nINFRA: every agent stopped by the Claude usage limit\n%s\nexit 2' "$LIMIT_MSG")
FAIL_LOG=$'Run tests\nFAIL test_login: expected 200, got 500'
L() { echo "https://github.com/owner/repo/actions/runs/$1/job/$2"; }        # L <run> <job>: a check's link
cdir() { echo "docs/changes/2026-12-01-0000-issue-$1-checks"; }
# chk <name> <bucket> [link] [state]: one check as `gh pr checks --json name,bucket,state,link` prints it
chk() {
  jq -cn --arg n "$1" --arg b "$2" --arg l "${3:-}" --arg s "${4:-}" \
    '{name: $n, bucket: $b, link: $l,
      state: (if $s != "" then $s else {pass: "SUCCESS", fail: "FAILURE", cancel: "CANCELLED", pending: "IN_PROGRESS", skipping: "SKIPPED"}[$b] end)}'
}
serve() { local k=$1; shift; printf '%s\n' "$@" | jq -cs . >"$SC/checks.$k"; }  # serve <k> <check>...
joblog() { printf '%s\n' "$2" >"$SC/log.$1"; }                                   # joblog <job> <text>
fresh_log() { : >"$GHLOG"; rm -f "$SC/n"; }                                      # a new run, same scenario
new_scenario() { rm -rf "$SC"; mkdir -p "$SC"; fresh_log; }

# start <issue> [extra state JSON]: a change at the merge stage, with pull request #12, pushed on its branch
start() {
  local n=$1 extra=${2:-'{}'} c
  c=$(cdir "$n")
  git reset -q --hard; git clean -fdq; G switch -q main
  G switch -q -C "ai-dev/issue-$n" main
  mkdir -p "$c"
  jq -n --argjson n "$n" --argjson x "$extra" '{issue: $n, stage: "merge", round: 1, series_start: 0, pr: "12"} + $x' >"$c/state.json"
  echo "change $n" >src/cart.txt
  G add -A; G commit -q -m "change $n"; G push -q -f origin "ai-dev/issue-$n"
  G switch -q main
  new_scenario
}
# on_branch <issue> <command>...: change the branch as another run or a push would, then commit and push it
on_branch() {
  local n=$1; shift
  git reset -q --hard; git clean -fdq
  G switch -q "ai-dev/issue-$n"; "$@"; G add -A; G commit -q -m "edit #$n"; G push -q origin "ai-dev/issue-$n"; G switch -q main
}
set_merge() { jq '.stage = "merge"' "$(cdir "$1")/state.json" >"$WORK/s.json"; mv "$WORK/s.json" "$(cdir "$1")/state.json"; }
push_code() { echo "fix $RANDOM" >>src/cart.txt; }

# run_factory <issue> [env assignments...]: one run of the merge stage; its status in RC
RC=0
run_factory() {
  local n=$1; shift
  RC=0
  env "$@" FACTORY_LOG_DIR="$WORK/logs$n" FACTORY_SECURITY=0 .factory/core/bin/factory run "$n" --until merge </dev/null >"$WORK/run$n.log" 2>&1 || RC=$?
  [ "$RC" = 0 ] || tail -20 "$WORK/run$n.log"
}
state() { git show "ai-dev/issue-$1:$(cdir "$1")/state.json"; }
stage_is() { [ "$(state "$1" | jq -r .stage)" = "$2" ]; }
returns_are() { [ "$(state "$1" | jq -r '.checks_returns // 0')" = "$2" ]; }
blocking() { git show "ai-dev/issue-$1:$(cdir "$1")/blocking.md"; }
no_blocking() { ! git cat-file -e "ai-dev/issue-$1:$(cdir "$1")/blocking.md" 2>/dev/null; }
# Pipes read the whole input (no grep -q): under pipefail an early exit would fail the writer with SIGPIPE.
blocking_has() { blocking "$1" | grep -F -- "$2" >/dev/null; }
back_to_impl() { git log "ai-dev/issue-$1" --format=%s | grep -F 'the checks of #12 fail, back to implementation' >/dev/null; }
back_to_impl_count() { git log "ai-dev/issue-$1" --format=%s | grep -cF 'the checks of #12 fail, back to implementation' || true; }
labelled() { grep -qE "^gh issue edit $1 .*--add-label factory:$2( |$)" "$GHLOG"; }
stop_reason() { grep -qF "\"reason\":\"$1\"" "$GHLOG"; }
stop_count() { grep -c '<!-- factory-stop ' "$GHLOG" || true; }
# The stop comment of the run: from its marker to the next gh call.
stop_comment() { awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' "$GHLOG"; }
says() { stop_comment | grep -iF -- "$1" >/dev/null; }
reruns() { grep -cE '^gh run rerun ' "$GHLOG" || true; }
rerun_of() { grep -qE "^gh run rerun $1( |$)" "$GHLOG"; }
merged() { grep -q '^gh pr merge 12' "$GHLOG"; }

# ---- real failures ----

echo "a real failure of the change"
start 101
for i in $(seq -w 1 100); do echo "early line $i"; done >"$SC/log.11"
printf '2026-12-01T10:00:00.0000000Z %s\n' 'FAIL test_login: expected 200, got 500' >>"$SC/log.11"
serve 1 "$(chk lint fail "$(L 1 11)")" "$(chk tests pass "$(L 1 12)")"
run_factory 101
check "TC-001 the change returns to implementation" back_to_impl 101
check "TC-001 the blocking findings name the check" blocking_has 101 lint
check "TC-001 with its link" blocking_has 101 "$(L 1 11)"
check "TC-001 and the end of its log" blocking_has 101 'FAIL test_login: expected 200, got 500'
check "TC-001 only the end of a long log" nope blocking_has 101 'early line 001'
check "TC-001 no stop label is set" bash -c "! grep -qE 'add-label factory:(needs-input|needs-human|waiting-limit)' '$GHLOG'"

echo "a real failure among checks that could not run"
start 102
joblog 21 'FAIL x'; joblog 23 "$LIMIT_LOG"; : >"$SC/log.24"
serve 1 "$(chk ci-unit fail "$(L 2 21)")" "$(chk ci-build cancel "$(L 2 22)")" "$(chk ci-deploy fail "$(L 2 23)")" "$(chk ci-e2e fail "$(L 2 24)")"
run_factory 102
check "TC-002 the change returns to implementation" back_to_impl 102
check "TC-002 the findings name the real failure with its log" bash -c "git show 'ai-dev/issue-102:$(cdir 102)/blocking.md' | grep -q ci-unit && git show 'ai-dev/issue-102:$(cdir 102)/blocking.md' | grep -qx 'FAIL x'"
check "TC-002 and none of the other checks" bash -c "! git show 'ai-dev/issue-102:$(cdir 102)/blocking.md' | grep -qE 'ci-build|ci-deploy|ci-e2e|runs/2/job/2[234]'"
check "TC-002 nor the usage-limit message" nope blocking_has 102 'hit your 5-hour limit'

# ---- cancelled checks ----

echo "a cancelled check whose re-run passes"
start 103
serve 1 "$(chk ci cancel "$(L 3 31)")"
serve 2 "$(chk ci pass "$(L 3 32)")"
run_factory 103
check "TC-003 the check is re-run once" test "$(reruns)" = 1
check "TC-003 its run is the one re-run" rerun_of 3
check "TC-003 the merge stage continues" merged
check "TC-003 no return to implementation" nope back_to_impl 103
check "TC-003 no findings file" no_blocking 103
start 113
serve 1 "$(chk ci skipping "$(L 13 131)" CANCELLED)"
serve 2 "$(chk ci pass "$(L 13 132)")"
run_factory 113
check "TC-003 a check skipped after a cancellation is re-run too" bash -c "[ \"\$(grep -cE '^gh run rerun ' '$GHLOG')\" = 1 ] && grep -qE '^gh run rerun 13( |$)' '$GHLOG'"
check "TC-003 and the change is merged" merged

echo "passed and cancelled checks"
start 104
serve 1 "$(chk a pass "$(L 4 41)")" "$(chk b cancel "$(L 40 401)")" "$(chk c cancel "$(L 41 411)")"
serve 2 "$(chk a pass "$(L 4 41)")" "$(chk b pass "$(L 40 402)")" "$(chk c pass "$(L 41 412)")"
run_factory 104
check "TC-004 the cancelled checks are re-run" bash -c "grep -qE '^gh run rerun 40( |$)' '$GHLOG' && grep -qE '^gh run rerun 41( |$)' '$GHLOG'"
check "TC-004 the passed one is not" nope rerun_of 4
check "TC-004 the gate decides on their new result" merged

echo "a re-run check cancelled again"
start 105
serve 1 "$(chk ci cancel "$(L 5 51)")"
serve 2 "$(chk ci cancel "$(L 5 52)")"
run_factory 105
check "TC-005 the run stops for the owner" labelled 105 needs-input
check "TC-005 the stop comment names the check" says ci
check "TC-005 with its link" says "$(L 5 52)"
check "TC-005 the check is not re-run a second time" test "$(reruns)" = 1
check "TC-005 the change stays at the merge stage" stage_is 105 merge
check "TC-005 no return to implementation" nope back_to_impl 105

echo "a cancelled check does not count as a return"
start 106 '{"checks_returns": 0}'
serve 1 "$(chk ci cancel "$(L 6 61)")"
run_factory 106
check "TC-006 the run stops" labelled 106 needs-input
check "TC-006 the failed-checks return counter is still 0" returns_are 106 0

# ---- usage-limited checks ----

echo "a check stopped by the usage limit"
start 107
joblog 71 "$LIMIT_LOG"
serve 1 "$(chk ci fail "$(L 7 71)")"
run_factory 107
check "TC-007 the run ends without error" test "$RC" = 0
check "TC-007 it stops as a usage limit" stop_reason usage-limit
check "TC-007 labelled factory:waiting-limit" labelled 107 waiting-limit
check "TC-007 the stop comment names the check" says ci
check "TC-007 with its link" says "$(L 7 71)"
check "TC-007 the stop carries the reset time" grep -qE '"resets_at":"[0-9]{4}-[0-9]{2}-[0-9]{2}T16:40:00Z"' "$GHLOG"
check "TC-007 no return to implementation" nope back_to_impl 107
check "TC-007 no findings" no_blocking 107
check "TC-007 the change stays at the merge stage" stage_is 107 merge

echo "a check stopped by the project's own limit pattern"
start 108
joblog 81 $'Run evals\nError: quota exhausted for this account'
serve 1 "$(chk evals fail "$(L 8 81)")"
run_factory 108 FACTORY_LIMIT_PATTERN='quota exhausted'
check "TC-008 the run ends without error" test "$RC" = 0
check "TC-008 it stops as a usage limit" stop_reason usage-limit
check "TC-008 labelled factory:waiting-limit" labelled 108 waiting-limit
check "TC-008 naming the check and its link" bash -c "awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' '$GHLOG' | grep -q evals && grep -qF '$(L 8 81)' '$GHLOG'"
check "TC-008 with no reset time" nope grep -q '"resets_at"' "$GHLOG"

echo "two checks stopped by the usage limit"
start 109
joblog 91 "$LIMIT_LOG"; joblog 92 "$LIMIT_LOG"
serve 1 "$(chk limit-a fail "$(L 9 91)")" "$(chk limit-b fail "$(L 9 92)")"
run_factory 109
check "TC-009 one stop comment" test "$(stop_count)" = 1
check "TC-009 it names both checks" bash -c "awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' '$GHLOG' | grep -q limit-a && awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' '$GHLOG' | grep -q limit-b"
check "TC-009 with both links" bash -c "grep -qF '$(L 9 91)' '$GHLOG' && grep -qF '$(L 9 92)' '$GHLOG'"
check "TC-009 as a usage limit" labelled 109 waiting-limit

echo "a usage limit and a cancelled check"
start 110
joblog 101 "$LIMIT_LOG"
serve 1 "$(chk limited fail "$(L 10 101)")" "$(chk cancelled-job cancel "$(L 11 111)")"
run_factory 110
check "TC-010 it stops as a usage limit" labelled 110 waiting-limit
check "TC-010 naming the usage-limited check" says "$(L 10 101)"
check "TC-010 and not the cancelled one" nope says "$(L 11 111)"
check "TC-010 the cancelled check is not re-run before the stop" test "$(reruns)" = 0

echo "a usage limit and an unreadable log"
start 111
joblog 121 "$LIMIT_LOG"; : >"$SC/log.122"
serve 1 "$(chk limited fail "$(L 12 121)")" "$(chk silent fail "$(L 12 122)")"
run_factory 111
check "TC-011 it stops as a usage limit" labelled 111 waiting-limit
check "TC-011 not for the owner" nope labelled 111 needs-input
check "TC-011 naming the usage-limited check" says "$(L 12 121)"

echo "the same head commit usage-limited again and again"
start 114
joblog 141 "$LIMIT_LOG"
serve 1 "$(chk ci fail "$(L 14 141)")"
for i in 1 2 3; do
  fresh_log; run_factory 114
  check "TC-014 limit stop $i of 3 waits for the reset" labelled 114 waiting-limit
  check "TC-014 limit stop $i of 3 is not for the owner" nope labelled 114 needs-input
done
fresh_log; run_factory 114
check "TC-014 the fourth attempt stops for the owner" labelled 114 needs-input
check "TC-014 naming the check" says ci
check "TC-014 with its link" says "$(L 14 141)"
check "TC-014 without the waiting-limit label" nope labelled 114 waiting-limit

echo "a new push restarts the count of limit stops"
start 115
joblog 151 "$LIMIT_LOG"
serve 1 "$(chk ci fail "$(L 15 151)")"
for i in 1 2 3; do fresh_log; run_factory 115; done
on_branch 115 push_code
fresh_log; run_factory 115
check "TC-015 the new head commit gets a normal usage-limit stop" labelled 115 waiting-limit
check "TC-015 not a stop for the owner" nope labelled 115 needs-input

echo "only consecutive limit stops count"
start 116
joblog 161 "$LIMIT_LOG"
serve 1 "$(chk ci fail "$(L 16 161)")"
for i in 1 2 3; do fresh_log; run_factory 116; done
joblog 161 "$FAIL_LOG"; fresh_log; run_factory 116
check "TC-016 a real failure interrupts the sequence" back_to_impl 116
on_branch 116 set_merge 116
joblog 161 "$LIMIT_LOG"; fresh_log; run_factory 116
check "TC-016 the next limit stop counts from one again" labelled 116 waiting-limit
check "TC-016 and is not a stop for the owner" nope labelled 116 needs-input

# ---- unreadable logs ----

echo "a failed check with an empty log"
start 117
: >"$SC/log.171"
serve 1 "$(chk e2e fail "$(L 17 171)")"
run_factory 117
check "TC-017 the run stops for the owner" labelled 117 needs-input
check "TC-017 no return to implementation" nope back_to_impl 117
check "TC-017 no findings written" no_blocking 117
check "TC-017 the change stays at the merge stage" stage_is 117 merge

echo "a failed check whose log holds only blank lines"
start 118
printf '\n   \n\t\n\n' >"$SC/log.181"
serve 1 "$(chk e2e fail "$(L 18 181)")"
run_factory 118
check "TC-018 the run stops for the owner" labelled 118 needs-input
check "TC-018 no return to implementation" nope back_to_impl 118
check "TC-018 no findings written" no_blocking 118
check "TC-018 the comment says the log could not be read" says 'could not be read'

echo "a failed check whose log cannot be fetched"
start 119
touch "$SC/logfail.191"
serve 1 "$(chk deploy fail "$(L 19 191)")"
run_factory 119
check "TC-019 the run stops for the owner" labelled 119 needs-input
check "TC-019 the comment names the check" says deploy
check "TC-019 says its log could not be read" says 'could not be read'
check "TC-019 and gives its link" says "$(L 19 191)"
check "TC-019 no return to implementation" nope back_to_impl 119

echo "a failed check without a link to a job log"
start 120
serve 1 "$(chk legacy fail "")"
run_factory 120
check "TC-020 the run stops for the owner" labelled 120 needs-input
check "TC-020 the comment names the check" says legacy
check "TC-020 says its log could not be read" says 'could not be read'
check "TC-020 and that it has no link" says 'no link'
check "TC-020 no return to implementation" nope back_to_impl 120

echo "the link to the factory's run"
start 121
: >"$SC/log.211"
serve 1 "$(chk e2e fail "$(L 21 211)")"
run_factory 121 GITHUB_RUN_ID=999 GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=owner/repo
check "TC-021 the comment links the factory's run" says 'https://github.com/owner/repo/actions/runs/999'
start 122
: >"$SC/log.221"
serve 1 "$(chk e2e fail "$(L 22 221)")"
run_factory 122
check "TC-021 a local run still gets the comment" bash -c "grep -q '<!-- factory-stop ' '$GHLOG' && grep -qF '$(L 22 221)' '$GHLOG'"
check "TC-021 without an empty run link" bash -c "! awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' '$GHLOG' | grep -qE '(^|[^a-z])[Rr]un( link)?:[[:space:]]*$|actions/runs/[[:space:]]*$'"

echo "two checks with unreadable logs"
start 123
: >"$SC/log.231"
serve 1 "$(chk x-check fail "$(L 23 231)")" "$(chk y-check fail "")"
run_factory 123
check "TC-022 one stop comment" test "$(stop_count)" = 1
check "TC-022 it names both checks" bash -c "awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' '$GHLOG' | grep -q x-check && awk '/^gh /{p=0} /<!-- factory-stop /{p=1} p' '$GHLOG' | grep -q y-check"
check "TC-022 the link of the one that has one" says "$(L 23 231)"
check "TC-022 and that the other has none" says 'no link'
check "TC-022 for the owner" labelled 123 needs-input

echo "an unreadable log and a cancelled check"
start 124
: >"$SC/log.241"
serve 1 "$(chk silent fail "$(L 24 241)")" "$(chk cancelled-job cancel "$(L 25 251)")"
run_factory 124
check "TC-023 the run stops for the owner" labelled 124 needs-input
check "TC-023 the cancelled check is not re-run first" test "$(reruns)" = 0

echo "no kind of check that could not run counts as a return"
start 125 '{"checks_returns": 1}'
joblog 252 "$LIMIT_LOG"
serve 1 "$(chk ci fail "$(L 25 252)")"
run_factory 125
check "TC-025 a usage-limit stop" labelled 125 waiting-limit
check "TC-025 leaves the counter unchanged" returns_are 125 1
: >"$SC/log.252"; fresh_log; run_factory 125
check "TC-025 an unreadable-log stop" bash -c "grep -qE '^gh issue edit 125 .*--add-label factory:needs-input' '$GHLOG' && grep -q 'could not be read' '$GHLOG'"
check "TC-025 leaves the counter unchanged" returns_are 125 1
serve 1 "$(chk ci cancel "$(L 25 253)")"; fresh_log; run_factory 125
check "TC-025 a cancelled-again stop" bash -c "grep -qE '^gh issue edit 125 .*--add-label factory:needs-input' '$GHLOG' && [ \"\$(grep -cE '^gh run rerun ' '$GHLOG')\" -ge 1 ]"
check "TC-025 leaves the counter unchanged" returns_are 125 1

# ---- re-runs refused ----

echo "a re-run refused by GitHub"
start 126
echo 'HTTP 403: Resource not accessible' >"$SC/refuse.26"
serve 1 "$(chk ci cancel "$(L 26 261)")"
run_factory 126
check "TC-026 the run stops for the owner" labelled 126 needs-input
check "TC-026 the comment names the check" says ci
check "TC-026 with its link" says "$(L 26 261)"
check "TC-026 and the reason" says 'HTTP 403: Resource not accessible'
check "TC-026 no return to implementation" nope back_to_impl 126

echo "a re-run refused after the usage limit"
start 127
joblog 271 "$LIMIT_LOG"
serve 1 "$(chk ci fail "$(L 27 271)")"
run_factory 127
check "TC-027 the first run waits for the reset" labelled 127 waiting-limit
echo 'run 27 no longer available' >"$SC/refuse.27"; fresh_log; run_factory 127
check "TC-027 the relaunch tries to re-run the check" rerun_of 27
check "TC-027 it stops for the owner" labelled 127 needs-input
check "TC-027 naming the check" says ci
check "TC-027 with its link" says "$(L 27 271)"
check "TC-027 and the reason" says 'no longer available'
check "TC-027 no return to implementation" nope back_to_impl 127

# ---- unchanged paths ----

echo "every check passed"
start 128
serve 1 "$(chk lint pass "$(L 28 281)")" "$(chk tests pass "$(L 28 282)")"
run_factory 128
check "TC-028 nothing is re-run" test "$(reruns)" = 0
check "TC-028 no stop" test "$(stop_count)" = 0
check "TC-028 the change is merged" merged
check "TC-028 the state reaches done" stage_is 128 "done"

echo "no check on the pull request"
start 129
serve 1
run_factory 129
check "TC-029 the change is merged" merged
check "TC-029 no stop" test "$(stop_count)" = 0
check "TC-029 nothing is re-run" test "$(reruns)" = 0

echo "a check still running, then passing"
start 130
serve 1 "$(chk ci pending "$(L 30 301)")"
serve 2 "$(chk ci pass "$(L 30 301)")"
run_factory 130
check "TC-030 the gate waits for it" test "$(grep -c '^gh pr checks' "$GHLOG")" -ge 2
check "TC-030 and merges" merged
check "TC-030 nothing is re-run" test "$(reruns)" = 0

echo "the allowed returns for real failures"
start 132 '{"checks_returns": 0}'
joblog 321 "$FAIL_LOG"
serve 1 "$(chk ci fail "$(L 32 321)")"
run_factory 132
check "TC-032 a real failure returns to implementation" test "$(back_to_impl_count 132)" = 1
on_branch 132 set_merge 132
serve 1 "$(chk ci cancel "$(L 33 331)")"; fresh_log; run_factory 132
check "TC-032 a cancelled check in between stops without a return" bash -c "grep -qE '^gh issue edit 132 .*--add-label factory:needs-input' '$GHLOG'"
serve 1 "$(chk ci fail "$(L 32 321)")"; fresh_log; run_factory 132
check "TC-032 the second real failure still returns to implementation" test "$(back_to_impl_count 132)" = 2
check "TC-032 and does not stop for exhausted returns yet" nope grep -q 'still fail after' "$GHLOG"
on_branch 132 set_merge 132
fresh_log; run_factory 132
check "TC-032 after the allowed returns the run stops for the owner" grep -q 'still fail after 2 returns to implementation' "$GHLOG"
check "TC-032 and returns no more" test "$(back_to_impl_count 132)" = 2

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
