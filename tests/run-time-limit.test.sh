#!/usr/bin/env bash
# A factory run cut by its job's time limit is retried like a crash (#207). GitHub ends a job that reaches its
# timeout-minutes with the run conclusion `cancelled`, like a run the owner cancels by hand. Whole supervisor passes
# (`factory supervise`, with and without --dry-run) run against a fake GitHub that keeps issues and comments, returns
# the factory runs, their jobs and the factory workflow file, and logs every call. Then the documentation checks.
# Offline: no GitHub, no Claude.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
BIN=$TMP/bin
mkdir -p "$BIN" "$TMP/repo"
TAB=$'\t'
HAND='cancelled by hand, waiting for the owner'
OLD='last run cancelled, no stop'
ALL_OUT=$TMP/all-passes.out # the stdout of every pass of this file (TC-021)
: >"$ALL_OUT"

# ---- the fake GitHub ----
# State in $FAKE_GH: issues.json ([{number, title, body, labels: [names], author, createdAt, comments: [{author, body,
# createdAt}]}]), runs.json (the factory runs, as `gh run list` gives them), jobs-<run id>.json (what `gh run view
# <id> --json jobs` gives; {"jobs": []} without it), workflow.yml (the factory workflow on the base branch, read through
# the contents API; a 404 without it, or when refuse-contents exists). Every call is logged, one line, to calls.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
S=$FAKE_GH
I=$S/issues.json
all="$*"
printf '%s\n' "${all//$'\n'/\\n}" >>"$S/calls"
fail() { echo "$1" >&2; exit 1; }
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
VIEW='{number, title, body, createdAt, labels: (.labels | map({name: .})), author: {login: .author}}'

if [ "$1" = api ]; then
  shift
  path=""
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method|-H|--header|-f|-F|--field|--raw-field|-q|--jq) shift ;;
      -*) ;;
      *) [ -n "$path" ] || path=${1#/} ;;
    esac
    shift
  done
  path=${path%%\?*}
  if [[ $path =~ contents/\.github/workflows/factory\.yml$ ]]; then
    [ ! -e "$S/refuse-contents" ] && [ -f "$S/workflow.yml" ] || fail 'gh: Not Found (HTTP 404)'
    cat "$S/workflow.yml"
  elif [[ $path =~ issues/([0-9]+)/comments$ ]]; then
    jq -c --argjson n "${BASH_REMATCH[1]}" '[.[] | select(.number == $n) | .comments // [] | to_entries[] |
      {id: (.key + 1), user: {login: .value.author}, body: .value.body, created_at: .value.createdAt}]' "$I"
  elif [[ $path =~ issues/[0-9]+/parent$ ]]; then fail 'gh: Not Found (HTTP 404)'
  elif [[ $path =~ issues/[0-9]+/(dependencies/blocked_by|sub_issues)$ ]]; then echo '[]'
  elif [[ $path =~ issues/([0-9]+)$ ]]; then
    jq -c --argjson n "${BASH_REMATCH[1]}" '[.[] | select(.number == $n) | {number, state: "open"}][0] // {}' "$I"
  else echo '{}'
  fi
  exit 0
fi

sub="$1 ${2:-}"
shift 2
num=""
if [[ ${1:-} =~ ^[0-9]+$ ]]; then num=$1; shift; fi
body="" label=""
while [ $# -gt 0 ]; do
  case $1 in
    -F|--body-file) if [ "$2" = - ]; then body=$(cat); else body=$(cat "$2"); fi; shift ;;
    -b|--body) body=$2; shift ;;
    -l|--label) label=$2; shift ;;
    -*) case ${2:-} in -*|"") ;; *) shift ;; esac ;;
  esac
  shift
done
case $sub in
  "issue list") jq -c --arg l "$label" "[.[] | select(\$l == \"\" or (.labels | index(\$l))) | $VIEW]" "$I" ;;
  "issue view") jq -c --argjson n "$num" ".[] | select(.number == \$n) | $VIEW" "$I" ;;
  "issue comment")
    jq --argjson n "$num" --arg b "$body" --arg t "$(now)" \
      'map(if .number == $n then .comments += [{author: "owner", body: $b, createdAt: $t}] else . end)' "$I" >"$I.tmp" && mv "$I.tmp" "$I" ;;
  "run list") cat "$S/runs.json" 2>/dev/null || echo '[]' ;;
  "run view") cat "$S/jobs-$num.json" 2>/dev/null || echo '{"jobs": []}' ;;
  "repo view") echo '{"nameWithOwner": "o/r"}' ;;
esac
exit 0
EOF
# The fake claude: the supervisor's probe prints the nonce it reads, as on a working runner; the ranking agent is down.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do [ "$a" != --json-schema ] || { echo 'ranking agent down' >&2; exit 1; }; done
cat .factory-probe
EOF
chmod +x "$BIN"/*

NOW_S=$(date -u +%s)
at() { date -u -d "@$((NOW_S - $1 * 60))" +%Y-%m-%dT%H:%M:%SZ; } # at <minutes>: that many minutes before now

GH=""
ISSUE=129 # the issue of the observed run, its number only a label in this fake GitHub
RUN_ID=50954555244
WORKFLOW_240=$'name: factory\non:\n  workflow_dispatch:\n    inputs:\n      issue: {description: \'Issue number\', required: true}\njobs:\n  factory:\n    runs-on: ubuntu-latest\n    timeout-minutes: 240\n    steps:\n      - run: .factory/core/bin/factory run "$ISSUE"\n'
new_github() {
  GH=$(mktemp -d "$TMP/gh.XXXXXX")
  echo '[]' >"$GH/issues.json"
  : >"$GH/calls"
  printf '%s' "$WORKFLOW_240" >"$GH/workflow.yml"
}
gh_issue() { # gh_issue <number> <labels, comma-separated>: an open issue of the owner
  jq --argjson n "$1" --arg l "$2" '. + [{number: $n, title: "Issue \($n)", body: "", labels: ($l | split(",") | map(select(length > 0))),
    author: "owner", createdAt: "2026-11-01T00:00:00Z", comments: []}]' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
}
stop_comment() { # stop_comment <issue> <minutes ago> <marker JSON>: the factory's stop comment
  jq --argjson n "$1" --arg t "$(at "$2")" --arg b "<!-- agent-factory -->"$'\n'"<!-- factory-stop $3 -->"$'\nStopped.' \
    'map(if .number == $n then .comments += [{author: "owner", body: $b, createdAt: $t}] else . end)' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
}
# last_run <ended minutes ago> <job minutes> [conclusion] [status]: the issue's only factory run, its job ran that long
last_run() {
  local end=$1 job=$2 conclusion=${3-cancelled} status=${4:-completed}
  jq -n --argjson id "$RUN_ID" --arg title "factory #$ISSUE" --arg s "$status" --arg c "$conclusion" --arg cr "$(at $((end + job + 1)))" --arg up "$(at "$end")" \
    '[{databaseId: $id, displayTitle: $title, status: $s, conclusion: (if $c == "" then null else $c end), createdAt: $cr, updatedAt: $up}]' >"$GH/runs.json"
  jq -n --arg st "$(at $((end + job)))" --arg en "$(at "$end")" --arg c "$conclusion" \
    '{jobs: [{name: "factory", status: "completed", conclusion: $c, startedAt: $st, completedAt: $en}]}' >"$GH/jobs-$RUN_ID.json"
}
# fixture <ended minutes ago> <job minutes> [conclusion]: issue #129 at the implement stage, with that last run
fixture() {
  new_github
  gh_issue "$ISSUE" factory:implement
  last_run "$@"
}

pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $GH/sout, exit status in $GH/src
  (cd "$TMP/repo" && env -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS \
    -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    PATH="$BIN:$PATH" FAKE_GH="$GH" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    "$ROOT/core/bin/factory" supervise "$@" >"$GH/sout" 2>"$GH/serr")
  echo $? >"$GH/src"
  cat "$GH/sout" >>"$ALL_OUT"
}
pass_ok() { [ "$(cat "$GH/src")" = 0 ] || { echo "the supervisor exited with $(cat "$GH/src"):"; tail -5 "$GH/serr"; }; }
line_of() { grep -E "^#$1${TAB}" "$GH/sout"; }
issue_line() { # issue_line <regex>: the summary line of #129 matches it
  local l
  l=$(line_of "$ISSUE")
  grep -qE -- "$1" <<<"$l" || printf 'the line of #%s does not match /%s/: "%s"\nsummary:\n%s\n' "$ISSUE" "$1" "$l" "$(cat "$GH/sout")"
}
no_old_text() { ! grep -qF -- "$OLD" "$GH/sout" || printf 'the summary still says "%s":\n%s\n' "$OLD" "$(cat "$GH/sout")"; }
writes() { grep -E '^(issue (comment|edit|close|create)|label (create|edit|delete)|workflow run)( |$)|^api .*(-X|--method) (POST|PATCH|PUT|DELETE)' "$GH/calls"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on_issue() { # no write call names #129
  local w
  w=$(writes | grep -E "^(issue (comment|edit|close) $ISSUE( |$)|workflow run .*issue=$ISSUE( |$))")
  [ -z "$w" ] || printf 'write calls for #%s:\n%s\n' "$ISSUE" "$w"
}
# The relaunch comments on #129 (a relaunch is a comment without the agent-factory marker: it starts the factory workflow).
relaunches() {
  jq -r --argjson n "$ISSUE" '[.[] | select(.number == $n) | .comments[] | select(.body | contains("<!-- factory-supervisor ") and contains("\"action\":\"relaunch\""))] | length' "$GH/issues.json"
}
relaunched_as_crash() {
  local c
  c=$(jq -r --argjson n "$ISSUE" '[.[] | select(.number == $n) | .comments[] | .body | select(contains("\"action\":\"relaunch\""))] | last // ""' "$GH/issues.json")
  grep -qF '"reason":"crash"' <<<"$c" || printf 'the relaunch comment is not a crash relaunch: %s\n' "${c:-(none)}"
}
is() { [ "$2" = "$3" ] || printf '%s: %s, expected %s\n' "$1" "${2:-(nothing)}" "${3:-(nothing)}"; }
launched() { # the issues whose factory workflow was dispatched
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$GH/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}

echo "a run cut by its time limit, real passes"
fixture 20 240
pass
p=""
add pass_ok
add is "relaunch comments on #$ISSUE" "$(relaunches)" 1
add relaunched_as_crash
add issue_line "^#$ISSUE${TAB}relaunch${TAB}busy${TAB}crash${TAB}"
add no_old_text
expect "TC-014 a run cancelled at its 240-minute limit 20 minutes ago, no stop: one pass relaunches #$ISSUE as a crash, once" "$p"
cp "$GH/sout" "$TMP/real-relaunch.out"
pass
p=""
add pass_ok
add is "relaunch comments on #$ISSUE after a second pass" "$(relaunches)" 1
add issue_line 'waiting for the run to start'
expect "TC-014 a second pass before the relaunched run starts does not relaunch #$ISSUE again" "$p"

fixture 5 240
pass
p=""
add pass_ok
add no_writes
add issue_line "^#$ISSUE${TAB}none${TAB}busy${TAB}.*retry 1 of 3 after "
add no_old_text
expect "TC-014 the same run ended 5 minutes ago: nothing is written, #$ISSUE waits busy for retry 1 of 3" "$p"

echo "a run cancelled by hand, real passes"
fixture 30 37
gh_issue 51 ""
pass
p=""
add pass_ok
add writes_on_issue
add issue_line "^#$ISSUE${TAB}none${TAB}free${TAB}.*${TAB}${HAND}\$"
add no_old_text
expect "TC-015 a run cancelled after 37 minutes, no stop: nothing is written for #$ISSUE, its line reads '$HAND', not busy" "$p"
p=""
add is "issues launched" "$(launched)" 51
expect "TC-015 the place #$ISSUE leaves free goes to the waiting issue #51" "$p"

echo "a cancelled run whose duration or limit is unknown"
unknown() { # unknown <what>: the line of #129 says cancelled by hand and nothing is written for it
  pass
  p=""
  add pass_ok
  add writes_on_issue
  add issue_line "${TAB}${HAND}\$"
  expect "TC-016 a run cancelled at 240 minutes $1 is handled as cancelled by hand: '$HAND', nothing written" "$p"
}
fixture 20 240
jq '.jobs |= map(.startedAt = null | .completedAt = null)' "$GH/jobs-$RUN_ID.json" >"$GH/j.json" && mv "$GH/j.json" "$GH/jobs-$RUN_ID.json"
unknown "whose job has no start or end time"
fixture 20 240
touch "$GH/refuse-contents"
unknown "when the factory workflow cannot be read"
fixture 20 240
printf 'name: factory\njobs:\n  factory:\n    runs-on: ubuntu-latest\n' >"$GH/workflow.yml"
unknown "when the factory workflow has no timeout-minutes"

echo "factory supervise --dry-run"
fixture 20 240
pass --dry-run
p=""
add pass_ok
add no_writes
add issue_line "^#$ISSUE${TAB}relaunch${TAB}"
add no_old_text
[ "$(head -1 "$GH/sout" | grep -c '(dry run)')" = 1 ] || p+="the first line does not say (dry run): $(head -1 "$GH/sout")"$'\n'
expect "TC-017 --dry-run on the #129 situation (cut at 240 minutes, stage label, no stop) prints a relaunch and writes nothing" "$p"
p=""
add is "the line of #$ISSUE in the dry run" "$(line_of "$ISSUE")" "$(grep -E "^#$ISSUE${TAB}" "$TMP/real-relaunch.out")"
expect "TC-017 the dry run prints the same decision for #$ISSUE as the real pass" "$p"

fixture 5 240
pass --dry-run
p=""
add pass_ok
add no_writes
add issue_line "^#$ISSUE${TAB}none${TAB}busy${TAB}.*retry 1 of 3 after "
expect "TC-017 --dry-run on the same run ended 5 minutes ago shows the wait for retry 1 of 3 and writes nothing" "$p"

fixture 30 37
pass --dry-run
p=""
add pass_ok
add no_writes
add issue_line "${TAB}${HAND}\$"
add no_old_text
expect "TC-018 --dry-run on a run cancelled after 37 minutes shows '$HAND' and writes nothing" "$p"

BLOCKED='{"reason":"blocked-env","stage":"implement","round":1}'
fixture 20 240 failure
stop_comment "$ISSUE" 19 "$BLOCKED"
pass --dry-run
failed_line=$(line_of "$ISSUE")
fixture 20 240
stop_comment "$ISSUE" 19 "$BLOCKED"
pass --dry-run
p=""
add pass_ok
add no_writes
add issue_line "^#$ISSUE${TAB}repair${TAB}busy${TAB}blocked-env${TAB}"
add is "the line of #$ISSUE" "$(line_of "$ISSUE")" "$failed_line"
expect "TC-019 --dry-run on a run cut at 240 minutes with a blocked stop after it shows the stop's decision, as for a failed run, and writes nothing" "$p"

echo "the old text is gone"
fixture 0 10 "" in_progress
pass --dry-run
p=""
add pass_ok
add issue_line 'a run is queued or in progress'
expect "TC-021 a run in progress is still shown as in progress" "$p"
p=""
o=$(grep -rnF -- "$OLD" core/)
[ -z "$o" ] || p+="core/ still holds \"$OLD\":"$'\n'"$o"$'\n'
o=$(grep -nF -- "$OLD" "$ALL_OUT")
[ -z "$o" ] || p+="a pass of this file printed \"$OLD\":"$'\n'"$o"$'\n'
expect "TC-021 neither core/ nor any pass of this file says '$OLD'" "$p"

echo "documentation"
section=$(awk '/^## Supervisor and repair[[:space:]]*$/ {on = 1; next} on && /^## / {exit} on' core/docs/WORKFLOW.md)
doc_problems() {
  [ -n "$section" ] || { echo "core/docs/WORKFLOW.md has no section Supervisor and repair"; return; }
  grep -iE 'time limit|timeout-minutes' <<<"$section" | grep -iE 'cancelled' | grep -qiE 'crash' ||
    echo "the section does not say that a run ended by the job's time limit (reported as cancelled) is resumed like a crash"
  grep -iE 'by hand' <<<"$section" | grep -qiE 'never[^.]*relaunch|not relaunch' ||
    echo "the section does not say that a run cancelled by hand is never relaunched"
  grep -qF -- "$HAND" <<<"$section" || echo "the section does not contain '$HAND'"
}
p=$(doc_problems)
expect "TC-020 core/docs/WORKFLOW.md, Supervisor and repair, says a run cut by its time limit is resumed like a crash and one cancelled by hand never, with '$HAND'" "$p"
SENTENCE="The supervisor retries a factory run cut by its job's time limit like a crash, instead of leaving the queue stuck; a run cancelled by hand says so in the summary."
p=""
# The fragment until the daily release, CHANGELOG.md after it: both are read together.
# Read whole before the search: grep -q at the end of a pipe exits at its match, and pipefail fails the writer it cuts (#230).
text=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qF -- "$SENTENCE" <<<"$text" ||
  p="neither CHANGELOG.md nor a changelog.d/ fragment says: $SENTENCE"
expect "TC-020 the changelog entry says the supervisor retries a run cut by its time limit like a crash" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
