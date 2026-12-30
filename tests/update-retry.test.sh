#!/usr/bin/env bash
# One more try after an update (#251, docs/specifications/update-retry): core/bin/supervisor.mjs run as a process, one
# pass per run, against a fake gh that holds the issues, their comments (a comment the supervisor posts is added to
# them, so the next pass reads it), the runs, and logs every call; FACTORY_VERSION_FILE names the installed version.
# A fake claude answers the probe. Then the documentation and changelog checks. Offline: no GitHub, no Claude.
set -uo pipefail
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
BIN=$TMP/bin
mkdir -p "$BIN"

# The fake gh. Fixture files in $FAKE_FIX: open.json (open issues, as `gh issue list --json` gives them), runs.json
# (factory runs), subs.json ({"<request>": [its sub-issues]}, which also gives each issue's parent), comments-<n>.json
# (the comments of #n, as the REST API gives them). A comment posted on #n is appended to comments-<n>.json with the
# current time and its body kept in posted/<time>-<n>. A file refuse-dispatch makes every workflow dispatch fail, a
# file refuse-dispatch-<n> only the dispatch for #n. Every call is logged, one line, to $FAKE_FIX/calls.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
fix=$FAKE_FIX
printf '%s\n' "$*" >>"$fix/calls"
case "$1 $2" in
  "run list") cat "$fix/runs.json"; exit 0 ;;
  "run view") echo '{"jobs": [{"name": "factory"}]}'; exit 0 ;;
  "pr view") echo '{"state": "OPEN"}'; exit 0 ;;
  "issue list")
    label=""
    prev=""
    for a in "$@"; do [ "$prev" != --label ] || label=$a; prev=$a; done
    if [ -n "$label" ]; then jq --arg l "$label" '[.[] | select(any(.labels[]; .name == $l))]' "$fix/open.json"; else cat "$fix/open.json"; fi
    exit 0 ;;
  "issue view") jq --argjson n "$3" '([.[] | select(.number == $n) | {labels, state: "OPEN"}][0]) // {labels: [], state: "CLOSED"}' "$fix/open.json"; exit 0 ;;
  "issue comment")
    n=$3
    body=$(cat)
    mkdir -p "$fix/posted"
    printf '%s\n' "$body" >"$fix/posted/$(date +%s%N)-$n"
    file=$fix/comments-$n.json
    [ -f "$file" ] || echo '[]' >"$file"
    jq --arg b "$body" --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '. + [{user: {login: "owner"}, body: $b, created_at: $at}]' "$file" >"$file.new" &&
      mv "$file.new" "$file"
    exit 0 ;;
  "issue create") cat >/dev/null; exit 0 ;;
  "issue edit"|"issue close"|"label create") exit 0 ;;
  "workflow run")
    n=""
    for a in "$@"; do case $a in issue=*) n=${a#issue=} ;; esac; done
    [ ! -e "$fix/refuse-dispatch" ] || { echo 'HTTP 422: dispatch refused' >&2; exit 1; }
    [ -z "$n" ] || [ ! -e "$fix/refuse-dispatch-$n" ] || { echo 'HTTP 422: dispatch refused' >&2; exit 1; }
    exit 0 ;;
esac
if [ "$1" = api ]; then
  path=$2
  [ "$path" = --paginate ] && path=$3
  n=${path#repos/o/r/issues/}
  n=${n%%/*}
  n=${n%%\?*}
  case $path in
    */comments\?*) if [ -f "$fix/comments-$n.json" ]; then cat "$fix/comments-$n.json"; else echo '[]'; fi ;;
    */events\?*) echo '[]' ;;
    */dependencies/blocked_by) echo '[]' ;;
    */parent)
      p=$(jq -r --argjson n "$n" 'first(to_entries[] | select(.value | index($n) != null) | .key) // empty' "$fix/subs.json")
      [ -n "$p" ] || { echo 'Not Found' >&2; exit 1; }
      echo "{\"number\": $p}" ;;
    */sub_issues\?*) jq --arg r "$n" '(.[$r] // []) | map({number: .})' "$fix/subs.json" ;;
    repos/o/r/issues/*) jq --argjson n "$n" 'if any(.[]; .number == $n) then {number: $n, state: "open"} else {number: $n, state: "closed"} end' "$fix/open.json" ;;
    *) echo "fake gh: unexpected $*" >&2; exit 1 ;;
  esac
  exit 0
fi
echo "fake gh: unexpected $*" >&2
exit 1
EOF
# The fake claude: the ranking agent fails (the queue goes by age); the probe prints the nonce it reads, or fails
# when the fixture has a file probe-fails.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  if [ "$a" = --json-schema ]; then cat >/dev/null; echo 'ranking agent down' >&2; exit 1; fi
done
[ ! -e "$FAKE_FIX/probe-fails" ] || { echo 'the Bash tool is not available' >&2; exit 1; }
cat .factory-probe
EOF
chmod +x "$BIN/gh" "$BIN/claude"

FIX=""
new_fixture() {
  FIX=$(mktemp -d "$TMP/fix.XXXXXX")
  mkdir "$FIX/work" "$FIX/posted"
  echo '[]' >"$FIX/runs.json"
  echo '{}' >"$FIX/subs.json"
  echo '[]' >"$FIX/open.json"
  : >"$FIX/calls"
}
installed() { printf '%s\n' "$1" >"$FIX/VERSION"; } # installed <version>: the content of the installed VERSION file
iss() { # iss <number> [labels, comma-separated]: one open issue by the owner
  jq -nc --argjson n "$1" --arg l "${2:-}" \
    '{number: $n, title: "Issue \($n)", body: "", labels: ($l | split(",") | map(select(length > 0)) | map({name: .})), author: {login: "owner"}, createdAt: "2026-10-01T00:00:00Z"}'
}
issues() { printf '%s\n' "$@" | jq -s . >"$FIX/open.json"; }
subs() { printf '%s\n' "$1" >"$FIX/subs.json"; }
soon() { date -u -d "+${1:-5} seconds" +%Y-%m-%dT%H:%M:%SZ; } # a time just after the comments of the last pass
rn() { # rn <issue> <status> <conclusion|-> <created> [updated]: one factory run, as JSON
  jq -nc --argjson n "$1" --arg s "$2" --arg c "$3" --arg at "$4" --arg up "${5:-$4}" \
    '{displayTitle: "factory #\($n)", status: $s, conclusion: (if $c == "-" then null else $c end), createdAt: $at, updatedAt: $up}'
}
runs() { printf '%s\n' "$@" | jq -s 'to_entries | map(.value + {databaseId: (.key + 1)})' >"$FIX/runs.json"; } # runs <run JSON>...
comment() { # comment <created at> <body lines>...: one comment of the owner's token, as JSON
  jq -nc --arg at "$1" --arg b "$(printf '%s\n' "${@:2}")" '{user: {login: "owner"}, body: $b, created_at: $at}'
}
comments() { local n=$1; shift; printf '%s\n' "$@" | jq -s . >"$FIX/comments-$n.json"; } # comments <n> <comment JSON>...
with_version() { # with_version <JSON object> <version>: the object with "version" (none when the version is -)
  if [ "$2" = - ]; then printf '%s' "$1"; else jq -c --arg v "$2" '. + {version: $v}' <<<"$1"; fi
}
stop_c() { # stop_c <at> <reason> <stage> <round> <version|->: a stop comment of a factory run
  comment "$1" '<!-- agent-factory -->' "<!-- factory-stop $(with_version "{\"reason\":\"$2\",\"stage\":\"$3\",\"round\":$4}" "$5") -->" 'The run stopped.'
}
sup_c() { # sup_c <at> <marker JSON>: a supervisor comment
  comment "$1" '<!-- agent-factory -->' "<!-- factory-supervisor $2 -->" 'The supervisor.'
}
give_up_c() { # give_up_c <at> <version|-> [progress] [reason]: the supervisor's give-up comment
  sup_c "$1" "$(with_version "{\"action\":\"give-up\",\"reason\":\"${4:-merge-failed}\",\"progress\":\"${3:-merge/1}\"}" "$2")"
}
retry_c() { # retry_c <at> <from> <to> [progress]: an update-retry comment of the supervisor
  sup_c "$1" "{\"action\":\"update-retry\",\"from\":\"$2\",\"to\":\"$3\",\"progress\":\"${4:-merge/1}\"}"
}
gave_up_with() { # gave_up_with <n> <version|->: #n stopped at merge/1 and the supervisor gave up on it under that version
  comments "$1" "$(stop_c 2026-11-01T00:00:00Z merge-failed merge 1 "$2")" "$(give_up_c 2026-11-01T01:00:00Z "$2")"
}
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $FIX/out, exit code in $FIX/rc
  : >"$FIX/calls"
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    FACTORY_VERSION_FILE="$FIX/VERSION" node "$ROOT/core/bin/supervisor.mjs" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
writes() { grep -E '^(issue (comment|edit|close|create)|label create|workflow run)( |$)' "$FIX/calls"; }
# The issues dispatched in the last pass: dispatches of the factory workflow, with the issue number as input.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$FIX/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
launched_is() { [ "$(launched)" = "$1" ] || echo "dispatched '$(launched)', expected '$1'"; }
launched_set_is() { # launched_set_is <numbers, ascending>: the issues dispatched, in any order
  local got
  got=$(launched | tr ' ' '\n' | sed '/^$/d' | sort -n | tr '\n' ' ' | sed 's/ $//')
  [ "$got" = "$1" ] || echo "dispatched '$got', expected '$1' in any order"
}
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on() { # writes_on <number>...: the write calls that name one of these issues
  local re
  re=$(IFS='|'; echo "$*")
  writes | grep -wE "$re" | sed 's/^/write call: /'
}
summary_line() { # summary_line <text>: the summary has this exact line
  grep -qxF -- "$1" "$FIX/out" || printf 'the summary has no line "%s":\n%s\n' "$1" "$(cat "$FIX/out")"
}
summary_has() { # summary_has <text>: a summary line contains the text
  grep -qF -- "$1" "$FIX/out" || printf 'the summary has no line with "%s":\n%s\n' "$1" "$(cat "$FIX/out")"
}
summary_lacks() { # summary_lacks <text>: no summary line contains the text
  ! grep -qF -- "$1" "$FIX/out" || printf 'the summary has a line with "%s":\n%s\n' "$1" "$(grep -F -- "$1" "$FIX/out")"
}
posted_on() { # the bodies of the comments posted on #n, oldest first
  local f
  for f in "$FIX"/posted/*-"$1"; do [ -f "$f" ] && cat "$f"; done
}
retry_comments() { # the number of update-retry comments posted on #n since the fixture was made
  local f c=0
  for f in "$FIX"/posted/*-"$1"; do [ -f "$f" ] && grep -qF '"action":"update-retry"' "$f" && c=$((c + 1)); done
  echo "$c"
}
retry_comments_are() { [ "$(retry_comments "$1")" = "$2" ] || echo "#$1 got $(retry_comments "$1") update-retry comments, expected $2"; }
RETRY_LINES='tried again after the update|waiting for a place to try again|version at its stop is unknown|installed version is unreadable|update retry failed'
retry_lines() { grep -E "$RETRY_LINES" "$FIX/out"; }

# #213 given up at the merge stage under 1.4.0; 1.6.0 is installed; one place is free.
s213() {
  new_fixture
  issues "$(iss 213 type:use-case,factory:needs-human)"
  gave_up_with 213 1.4.0
  installed 1.6.0
}
TRIED_213='#213 tried again after the update from 1.4.0 to 1.6.0'

echo "an issue the factory gave up on is tried again after an update"
s213
pass
p=""
add exit_ok
body=$(posted_on 213)
for word in 1.4.0 1.6.0 'tries once more' merge; do grep -qF -- "$word" <<<"$body" || p+="the comment on #213 does not contain \"$word\": $body"$'\n'; done
add retry_comments_are 213 1
expect "TC-003 one comment on #213 names 1.4.0 and 1.6.0, says the factory tries once more and names the merge stage" "$p"
p=""
c=$(grep -nE '^issue comment 213( |$)' "$FIX/calls" | head -1 | cut -d: -f1)
d=$(grep -nE '^workflow run .*issue=213( |$)' "$FIX/calls" | head -1 | cut -d: -f1)
{ [ -n "$c" ] && [ -n "$d" ] && [ "$c" -lt "$d" ]; } || p+="the comment (call ${c:-none}) is not posted before the dispatch (call ${d:-none}):"$'\n'"$(cat "$FIX/calls")"$'\n'
expect "TC-003 the comment on #213 is posted before the dispatch of its run" "$p"
p=""
add launched_is 213
fields=$(grep -E '^workflow run ' "$FIX/calls" | grep -oE '(-f|-F|--field|--raw-field) [^ =]+=' | grep -vE ' issue=$')
[ -z "$fields" ] || p+="the dispatch passes more than the issue: $fields"$'\n'
expect "TC-003 the factory workflow is dispatched for #213 with the issue only: its run resumes where it stopped" "$p"
p=""
add summary_line "$TRIED_213"
expect "TC-003 the summary has the line \"$TRIED_213\"" "$p"

p=""
for i in 2 3; do
  pass
  add exit_ok
  w=$(writes_on 213)
  [ -z "$w" ] || p+="pass $i: $w"$'\n'
done
add retry_comments_are 213 1
expect "TC-005 two more passes with 1.6.0 installed post no second comment and dispatch nothing for #213" "$p"

echo "one try per installed version"
# #213 was tried again under 1.6.0; its new run stopped with a merge conflict under 1.6.0.
new_fixture
issues "$(iss 213 type:use-case,factory:needs-human)"
comments 213 "$(stop_c 2026-11-01T00:00:00Z merge-failed merge 1 1.4.0)" "$(give_up_c 2026-11-01T01:00:00Z 1.4.0)" \
  "$(retry_c 2026-11-02T00:00:00Z 1.4.0 1.6.0)" "$(stop_c 2026-11-02T01:00:00Z merge-conflict merge 1 1.6.0)"
runs "$(rn 213 completed failure 2026-11-02T00:05:00Z 2026-11-02T01:00:00Z)"
installed 1.6.0
p=""
for i in 1 2; do
  pass
  add exit_ok
  w=$(writes_on 213)
  [ -z "$w" ] || p+="pass $i with 1.6.0: $w"$'\n'
done
installed 1.7.0
pass
add exit_ok
add launched_is 213
add retry_comments_are 213 1
body=$(posted_on 213)
for v in 1.6.0 1.7.0; do grep -qF -- "$v" <<<"$body" || p+="the comment of the 1.7.0 pass does not name $v: $body"$'\n'; done
expect "TC-007 after a merge conflict under 1.6.0, passes with 1.6.0 do nothing; the 1.7.0 pass comments (1.6.0, 1.7.0) and dispatches once" "$p"

new_fixture
issues "$(iss 213 type:use-case,factory:needs-human)"
gave_up_with 213 1.6.0
installed 1.5.0
pass
p=""
add exit_ok
add writes_on 213
add summary_lacks 'tried again'
expect "TC-009 a give-up under 1.6.0 with 1.5.0 installed: no comment, no dispatch, no update-retry line" "$p"

echo "stops that wait for the owner"
new_fixture
issues "$(iss 401 type:use-case,factory:needs-input)" "$(iss 402 type:use-case,factory:needs-human)" "$(iss 403 type:use-case,factory:needs-human)" \
  "$(iss 404 type:use-case,factory:implement)" "$(iss 405 type:use-case,factory:needs-human)" "$(iss 406 type:use-case,factory:needs-input)"
comments 401 "$(stop_c 2026-11-01T00:00:00Z questions spec 0 1.4.0)"
comments 402 "$(stop_c 2026-11-01T00:00:00Z one-way merge 1 1.4.0)"
comments 403 "$(stop_c 2026-11-01T00:00:00Z sensitive merge 1 1.4.0)"
comments 404 "$(stop_c 2026-11-01T00:00:00Z error implement 1 1.4.0)"
comments 405 "$(stop_c 2026-11-01T00:00:00Z gate testcases 0 1.4.0)" \
  "$(sup_c 2026-11-01T01:00:00Z '{"action":"repair","reason":"gate","progress":"testcases/0","attempt":1}')" \
  "$(sup_c 2026-11-01T02:00:00Z '{"action":"one-way","reason":"repair-one-way","progress":"testcases/0","pr":77}')"
comments 406 "$(stop_c 2026-11-01T00:00:00Z max-rounds review 3 1.4.0)"
runs "$(rn 404 completed cancelled 2026-11-02T00:00:00Z 2026-11-02T00:10:00Z)"
installed 1.6.0
MAX=10 pass
p=""
add exit_ok
add no_writes
add summary_lacks 'tried again'
expect "TC-011 questions, a one-way door, sensitive files, a run cancelled by hand, a one-way repair and max-rounds: nothing is posted or dispatched" "$p"

new_fixture
issues "$(iss 301 type:use-case,factory:needs-human,factory-hold)"
gave_up_with 301 1.4.0
gave_up_with 302 1.4.0
installed 1.6.0
MAX=3 pass
p=""
add exit_ok
add writes_on 301 302
add summary_lacks 'tried again'
expect "TC-013 a held give-up #301 and a closed give-up #302 under 1.4.0, 1.6.0 installed: nothing posted or dispatched for either" "$p"

echo "the new try is a fresh start"
# #213 at merge/: 3 crash relaunches, 2 repairs, a give-up under 1.4.0, an update retry under 1.6.0, then its run failed.
new_fixture
issues "$(iss 213 type:use-case,factory:merge)"
comments 213 \
  "$(sup_c 2026-10-20T00:00:00Z '{"action":"relaunch","reason":"crash","progress":"merge/","counted":true,"attempt":1}')" \
  "$(sup_c 2026-10-21T00:00:00Z '{"action":"relaunch","reason":"crash","progress":"merge/","counted":true,"attempt":2}')" \
  "$(sup_c 2026-10-22T00:00:00Z '{"action":"relaunch","reason":"crash","progress":"merge/","counted":true,"attempt":3}')" \
  "$(sup_c 2026-10-23T00:00:00Z '{"action":"repair","reason":"crash","progress":"merge/","attempt":1}')" \
  "$(sup_c 2026-10-24T00:00:00Z '{"action":"repair","reason":"crash","progress":"merge/","attempt":2}')" \
  "$(give_up_c 2026-10-25T00:00:00Z 1.4.0 merge/ crash)" \
  "$(retry_c 2026-11-01T12:00:00Z 1.4.0 1.6.0 merge/)"
runs "$(rn 213 completed failure 2026-11-02T00:00:00Z 2026-11-02T00:30:00Z)"
installed 1.6.0
pass
p=""
add exit_ok
body=$(posted_on 213)
grep -qF '"action":"relaunch"' <<<"$body" || p+="no relaunch comment on #213: $body"$'\n'
! grep -qF '"action":"give-up"' <<<"$body" || p+="a give-up comment was posted on #213: $body"$'\n'
! grep -qE '^issue edit 213 .*factory:needs-human' "$FIX/calls" || p+="#213 was labelled factory:needs-human again"$'\n'
expect "TC-016 the failed run of an update retry is relaunched, not given up: the relaunches and repairs before it do not count" "$p"

echo "places and order"
# FACTORY_MAX_ACTIVE=3, nothing running: #10 and #11 given up under 1.4.0, #50 ready to launch.
new_fixture
issues "$(iss 10 type:use-case,factory:needs-human)" "$(iss 11 type:use-case,factory:needs-human)" "$(iss 50 type:use-case)"
gave_up_with 10 1.4.0
gave_up_with 11 1.4.0
installed 1.6.0
MAX=3 pass
p=""
add exit_ok
add launched_set_is '10 11 50'
add retry_comments_are 10 1
add retry_comments_are 11 1
expect "TC-019 three free places: #10 and #11 are tried again and #50 is launched with the third place" "$p"

# FACTORY_MAX_ACTIVE=2: #1 in development; #10 (must), #11 (should), #12 (could) given up under 1.4.0; #50 ready.
s022() {
  new_fixture
  issues "$(iss 1 type:use-case,factory:implement)" "$(iss 100 type:request,priority:must)" "$(iss 101 type:request,priority:should)" \
    "$(iss 102 type:request,priority:could)" "$(iss 12 type:use-case,factory:needs-human)" "$(iss 11 type:use-case,factory:needs-human)" \
    "$(iss 10 type:use-case,factory:needs-human)" "$(iss 50 type:use-case)"
  subs '{"100": [10], "101": [11], "102": [12]}'
  gave_up_with 10 1.4.0
  gave_up_with 11 1.4.0
  gave_up_with 12 1.4.0
  runs "$(rn 1 in_progress - 2026-11-03T00:00:00Z)"
  installed 1.6.0
}
WAIT_11='#11 waiting for a place to try again after the update from 1.4.0 to 1.6.0'
WAIT_12='#12 waiting for a place to try again after the update from 1.4.0 to 1.6.0'
s022
MAX=2 pass
p=""
add exit_ok
add launched_is 10
add retry_comments_are 10 1
add summary_line '#10 tried again after the update from 1.4.0 to 1.6.0'
add summary_line "$WAIT_11"
add summary_line "$WAIT_12"
expect "TC-022 one free place: #10 (must) is tried again, #11 and #12 wait for a place, and #50 is not launched" "$p"

in_pass() { local o; o=$("${@:2}"); [ -z "$o" ] || printf '%s: %s\n' "$1" "$o"; } # in_pass <name> <check...>
p=""
ENDED_1=$(rn 1 completed success 2026-11-03T00:00:00Z)
runs "$ENDED_1" "$(rn 10 in_progress - "$(soon)")"
MAX=2 pass
add in_pass 'pass 2 (#1 ended, #10 runs)' exit_ok
add in_pass 'pass 2 (#1 ended, #10 runs)' launched_is 11
add in_pass 'pass 2 (#1 ended, #10 runs)' summary_line '#11 tried again after the update from 1.4.0 to 1.6.0'
add in_pass 'pass 2 (#1 ended, #10 runs)' summary_line "$WAIT_12"
runs "$ENDED_1" "$(rn 10 completed success "$(soon)")" "$(rn 11 in_progress - "$(soon)")"
MAX=2 pass
add in_pass 'pass 3 (#10 ended, #11 runs)' exit_ok
add in_pass 'pass 3 (#10 ended, #11 runs)' launched_is 12
runs "$ENDED_1" "$(rn 10 completed success "$(soon)")" "$(rn 11 completed success "$(soon)")" "$(rn 12 in_progress - "$(soon)")"
MAX=2 pass
add in_pass 'pass 4 (#11 ended, #12 runs)' exit_ok
add in_pass 'pass 4 (#11 ended, #12 runs)' launched_is 50
add retry_comments_are 10 1
add retry_comments_are 11 1
add retry_comments_are 12 1
expect "TC-023 pass 2 tries #11 again (#12 waits), pass 3 tries #12, and #50 is launched only in pass 4; one comment each" "$p"

echo "unknown or unreadable versions, refused starts"
UNKNOWN_213='#213 the factory version at its stop is unknown, waiting for the owner'
for v in - 'v?' ''; do
  new_fixture
  issues "$(iss 213 type:use-case,factory:needs-human)"
  if [ "$v" = - ]; then gave_up_with 213 -; else gave_up_with 213 "$v"; fi
  installed 1.6.0
  pass
  p=""
  add exit_ok
  add no_writes
  add summary_line "$UNKNOWN_213"
  expect "TC-025 a give-up with $([ "$v" = - ] && echo 'no version' || echo "version '$v'"): nothing posted or dispatched, the summary says the version is unknown, exit 0" "$p"
done

# #213 eligible, #220 crashed with an error and due for a relaunch, #50 ready; FACTORY_MAX_ACTIVE=3.
s027() {
  new_fixture
  issues "$(iss 213 type:use-case,factory:needs-human)" "$(iss 220 type:use-case,factory:implement)" "$(iss 50 type:use-case)"
  gave_up_with 213 1.4.0
  comments 220 "$(stop_c 2026-11-01T00:00:00Z error implement 1 1.4.0)"
  runs "$(rn 220 completed failure 2026-10-31T23:50:00Z 2026-11-01T00:00:00Z)"
}
for content in missing empty garbage; do
  s027
  case $content in
    missing) rm -f "$FIX/VERSION" ;;
    empty) : >"$FIX/VERSION" ;;
    garbage) echo 'not a version' >"$FIX/VERSION" ;;
  esac
  MAX=3 pass
  p=""
  add exit_ok
  add writes_on 213
  grep -qE '^issue comment 220( |$)' "$FIX/calls" || p+="#220 was not relaunched"$'\n'
  add launched_is 50
  add summary_line 'update retries: the installed version is unreadable'
  expect "TC-027 VERSION file $content: no update retry, #220 is relaunched, #50 launched, the summary says the installed version is unreadable" "$p"
done

s213
touch "$FIX/refuse-dispatch"
pass
p=""
add exit_ok
add summary_has '#213 update retry failed to start: '
add summary_lacks "$TRIED_213"
expect "TC-028 a refused dispatch: the summary reports the failed start of #213's update retry" "$p"
rm -f "$FIX/refuse-dispatch"
pass
p=""
add exit_ok
add launched_is 213
add summary_line "$TRIED_213"
expect "TC-028 the next pass, with the dispatch accepted, tries #213 again" "$p"

# Refused starts and a failed probe in the same pass. Nothing runs; #10 (and #11) given up under 1.4.0, #50 ready.
s029() {
  new_fixture
  local n
  for n in "$@"; do gave_up_with "$n" 1.4.0; done
  issues "$(for n in "$@"; do iss "$n" type:use-case,factory:needs-human; done)" "$(iss 50 type:use-case)"
  installed 1.6.0
}
dispatched() { launched | tr ' ' '\n' | grep -qxF -- "$1" || echo "#$1 was not dispatched: '$(launched)'"; }
not_dispatched() { ! launched | tr ' ' '\n' | grep -qxF -- "$1" || echo "#$1 was dispatched: '$(launched)'"; }
s029 10
touch "$FIX/refuse-dispatch-10"
MAX=1 pass
p=""
add exit_ok
add summary_has '#10 update retry failed to start: '
add summary_line 'queue: 0 of 1 in development; order #50'
add dispatched 50
expect "TC-029 one place, the start of #10's update retry refused, no retry waiting: the queue counts 0 busy and #50 gets the place" "$p"

s029 10 11
touch "$FIX/refuse-dispatch-10"
MAX=1 pass
p=""
add exit_ok
add summary_has '#10 update retry failed to start: '
add not_dispatched 50
expect "TC-029 one place, #10's start refused while #11 is eligible: the freed place does not go to the new issue #50" "$p"

s029 10
touch "$FIX/probe-fails"
MAX=2 pass
p=""
add exit_ok
grep -qE "^#10"$'\t'"none"$'\t'"free"$'\t'".*probe: runner broken" "$FIX/out" ||
  p+="no decision line '#10, none, free, probe: runner broken':"$'\n'"$(cat "$FIX/out")"$'\n'
add summary_has 'queue: 0 of 2 in development'
add retry_comments_are 10 0
add not_dispatched 10
add not_dispatched 50
expect "TC-029 a failed probe: #10's update retry is not started, is free, and the queue counts 0 of 2 in development" "$p"

echo "dry run"
s213
pass --dry-run
p=""
add exit_ok
add summary_line "$TRIED_213"
add no_writes
expect "TC-030 factory supervise --dry-run prints \"$TRIED_213\" and posts, labels and dispatches nothing" "$p"

s022
MAX=2 pass --dry-run
dry1=$(retry_lines)
MAX=2 pass --dry-run
dry2=$(retry_lines)
p=""
add no_writes
MAX=2 pass
real=$(retry_lines)
[ -n "$real" ] || p+="the real pass printed no update-retry line"$'\n'
[ "$dry1" = "$real" ] || p+="dry run and real pass differ:"$'\n'"--- dry run"$'\n'"$dry1"$'\n'"--- real"$'\n'"$real"$'\n'
[ "$dry1" = "$dry2" ] || p+="two dry runs differ:"$'\n'"$dry1"$'\n'"---"$'\n'"$dry2"$'\n'
expect "TC-031 --dry-run prints the same tried-again and waiting lines as a real pass on the same state, twice alike" "$p"

new_fixture
issues "$(iss 213 type:use-case,factory:needs-human)"
gave_up_with 213 -
installed 1.6.0
pass --dry-run
p=""
add summary_line "$UNKNOWN_213"
add no_writes
s027
rm -f "$FIX/VERSION"
MAX=3 pass --dry-run
add summary_line 'update retries: the installed version is unreadable'
add no_writes
expect "TC-031 --dry-run prints the unknown-version and unreadable-version lines too, and writes nothing" "$p"

echo "the version a stop records"
# stop_marker of lib.sh, as a run calls it: FACTORY_BIN is the scripts' folder, VERSION is next to it, state.json
# holds the stage and round. marker_json <VERSION content|-> <reason> [extra JSON]: the marker's JSON, keys sorted.
LIBT=$TMP/lib
mkdir -p "$LIBT/core/bin"
echo '{"stage": "merge", "round": 1}' >"$LIBT/state.json"
marker_json() {
  if [ "$1" = - ]; then rm -f "$LIBT/core/VERSION"; else printf '%s' "$1" >"$LIBT/core/VERSION"; fi
  bash -c 'source "$1/core/bin/lib.sh"; FACTORY_BIN=$2; STATE=$3; stop_marker "${@:4}"' _ "$ROOT" "$LIBT/core/bin" "$LIBT/state.json" "${@:2}" |
    sed -nE 's/^<!-- factory-stop (\{.*\}) -->$/\1/p' | jq -cS . 2>&1
}
is_json() { [ "$2" = "$3" ] || printf '%s: got %s, expected %s\n' "$1" "${2:-nothing}" "$3"; } # is_json <what> <got> <expected>
p=""
add is_json 'VERSION 1.4.0' "$(marker_json $'1.4.0\n' merge-conflict)" '{"reason":"merge-conflict","round":1,"stage":"merge","version":"1.4.0"}'
add is_json 'VERSION " 1.4.0 " with blank lines' "$(marker_json $' 1.4.0 \n\n' merge-conflict)" '{"reason":"merge-conflict","round":1,"stage":"merge","version":"1.4.0"}'
expect "TC-002 a run's merge-conflict stop marker records the installed version from VERSION next to the scripts, blanks removed" "$p"
p=""
add is_json 'no VERSION file' "$(marker_json - merge-conflict)" '{"reason":"merge-conflict","round":1,"stage":"merge"}'
expect "TC-024 with no readable VERSION, the stop marker has no version (the supervisor sees it as unknown)" "$p"
p=""
add is_json 'extra object with a version' "$(marker_json $'1.4.0\n' base-bug '{"version":"9.9.9","waiting_on":5}')" \
  '{"reason":"base-bug","round":1,"stage":"merge","version":"9.9.9","waiting_on":5}'
expect "TC-002 the fields of the extra object passed to stop_marker come after the version and win" "$p"

# #230 stopped on a failed gate at testcases/0 under 1.6.0, and its two repairs did not help: the pass gives up.
s230() {
  new_fixture
  issues "$(iss 230 type:use-case,factory:testcases)"
  comments 230 "$(stop_c 2026-11-01T00:00:00Z gate testcases 0 1.6.0)" \
    "$(sup_c 2026-11-01T01:00:00Z '{"action":"repair","reason":"gate","progress":"testcases/0","attempt":1}')" \
    "$(sup_c 2026-11-01T02:00:00Z '{"action":"repair","reason":"gate","progress":"testcases/0","attempt":2}')"
}
give_up_version() { # the version in the give-up marker posted on #n by the last passes ("none" without one)
  posted_on "$1" | sed -nE 's/^<!-- factory-supervisor (\{.*"action":"give-up".*\}) -->$/\1/p' | tail -1 | jq -r '.version // "none"' 2>&1
}
s230
installed 1.6.0
pass
p=""
add exit_ok
v=$(give_up_version 230)
[ "$v" = 1.6.0 ] || p+="the give-up marker posted on #230 has version '${v:-no give-up posted}', expected 1.6.0: $(posted_on 230)"$'\n'
expect "TC-006 a give-up posted by a pass with 1.6.0 installed records \"version\":\"1.6.0\" in its marker" "$p"
installed 1.7.0
pass
p=""
add exit_ok
add launched_is 230
add retry_comments_are 230 1
add summary_line '#230 tried again after the update from 1.6.0 to 1.7.0'
expect "TC-006 that give-up is tried again by the first pass with 1.7.0 installed (from 1.6.0 to 1.7.0)" "$p"

s230
rm -f "$FIX/VERSION"
pass
p=""
add exit_ok
v=$(give_up_version 230)
[ "$v" = none ] || p+="the give-up marker posted on #230 has version '${v:-no give-up posted}', expected none: $(posted_on 230)"$'\n'
expect "TC-024 a give-up posted while the installed version is unreadable records no version" "$p"

echo "documentation"
section() { awk -v h="$2" '$0 == h {on = 1; next} on && /^## / {exit} on' "$1"; } # section <file> <heading line>
s=$(section core/docs/WORKFLOW.md '## Supervisor and repair')
p=""
[ -n "$s" ] || p+="core/docs/WORKFLOW.md has no section ## Supervisor and repair"$'\n'
grep -qiE 'update' <<<"$s" || p+="the section does not mention updates"$'\n'
grep -qiE 'give-up|gives up|gave up|given up' <<<"$s" || p+="the section does not name a give-up among the stops tried again"$'\n'
grep -qF 'merge-conflict' <<<"$s" || p+="the section does not name the merge-conflict stop"$'\n'
grep -qiE 'once per (installed )?version' <<<"$s" || p+="the section does not say once per installed version"$'\n'
grep -qiE 'newer' <<<"$s" || p+="the section does not say only for a newer version"$'\n'
grep -qiE '(wait|waiting) for the owner' <<<"$s" || p+="the section does not say the stops that wait for the owner are not tried"$'\n'
grep -qiE 'before (any )?new issues?' <<<"$s" || p+="the section does not say update retries take free places before new issues"$'\n'
grep -qiE 'priority' <<<"$s" && grep -qiE 'lowest (issue )?number' <<<"$s" || p+="the section does not give the order: request priority, then lowest number"$'\n'
expect "TC-032 WORKFLOW.md, Supervisor and repair, says which stops are tried again after an update, once per newer version, and their place in the queue" "$p"

o=$(cat docs/OPERATING.md)
p=""
grep -qiE 'once more|one more try|one new try' <<<"$o" || p+="docs/OPERATING.md does not say an issue is tried once more after an update"$'\n'
grep -qiE 'gave up|given up|gives up' <<<"$o" || p+="docs/OPERATING.md does not name the issues the factory gave up on"$'\n'
grep -qiE 'merge conflict' <<<"$o" || p+="docs/OPERATING.md does not name the stops with a merge conflict"$'\n'
grep -qiE 'newer version' <<<"$o" || p+="docs/OPERATING.md does not say an update to a newer version"$'\n'
for stopname in questions one-way sensitive 'cancelled by hand'; do
  grep -qiF -- "$stopname" <<<"$o" || p+="docs/OPERATING.md does not name \"$stopname\" among the stops that still need the owner"$'\n'
done
expect "TC-033 OPERATING.md says a given-up or merge-conflict issue is tried once more after an update, and which stops still need the owner" "$p"

u=$(cat core/docs/UPDATING.md)
p=""
grep -qiE 'first (supervisor )?pass(es)?' <<<"$u" || p+="core/docs/UPDATING.md does not speak of the first supervisor passes after an update"$'\n'
grep -qiE 'resume' <<<"$u" || p+="core/docs/UPDATING.md does not say they may resume issues the factory had stopped on"$'\n'
expect "TC-034 UPDATING.md says the first supervisor passes after an update may resume issues the factory had stopped on" "$p"

# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE="After an update, the supervisor tries once more the issues it had given up on, or that stopped with a merge conflict, with the new version."
p=""
frags=()
for f in changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$SENTENCE" "$f" && frags+=("$f")
done
[ "${#frags[@]}" -gt 0 ] || grep -qF -- "$SENTENCE" CHANGELOG.md || p+="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"$'\n'
for f in "${frags[@]}"; do o=$(tools/release.sh check "$f") || p+="$o"$'\n'; done
expect "TC-035 the changelog says the supervisor tries once more, after an update, the issues it had given up on, in a well-formed fragment" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
