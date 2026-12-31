#!/usr/bin/env bash
# An issue that waits for another issue frees its place (#274): core/bin/supervisor.mjs run as a process, one pass per
# run, against a fake gh that answers from a fixture (open issues, runs, sub-issues, the comments of each issue) and logs
# every call, and a fake claude (probe and ranking agent). Then the documentation checks. Offline: no GitHub, no Claude.
set -uo pipefail
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
# shellcheck disable=SC2001 # indents every line
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
BIN=$TMP/bin
mkdir -p "$BIN"
TAB=$'\t'

# The fake gh. Fixture files in $FAKE_FIX: open.json (open issues, as `gh issue list --json` gives them; an issue not in
# it is closed), runs.json (factory runs), subs.json ({"<request>": [its sub-issues]}, which also gives each issue's
# parent), comments-<n>.json (the comments of #n, as the REST API gives them). A comment posted on #n is appended to
# comments-<n>.json and its body kept in posted/<time>-<n>. A file view-fail-<n> makes the read of #n's state fail as
# GitHub does when it errs. Every call is logged, one line, to $FAKE_FIX/calls.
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
  "issue view")
    [ ! -e "$fix/view-fail-$3" ] || { echo 'HTTP 502: Bad Gateway' >&2; exit 1; }
    jq --argjson n "$3" '([.[] | select(.number == $n) | {labels, state: "OPEN"}][0]) // {labels: [], state: "CLOSED"}' "$fix/open.json"
    exit 0 ;;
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
  "workflow run") exit 0 ;;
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
# The fake claude: the ranking agent fails (the queue goes by age); the probe prints the nonce it reads, as on a
# working runner.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  if [ "$a" = --json-schema ]; then cat >/dev/null; echo 'ranking agent down' >&2; exit 1; fi
done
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
iss() { # iss <number> [labels, comma-separated] [author] [body]: one open issue (by the owner by default)
  jq -nc --argjson n "$1" --arg l "${2:-}" --arg a "${3:-owner}" --arg b "${4:-}" \
    '{number: $n, title: "Issue \($n)", body: $b, labels: ($l | split(",") | map(select(length > 0)) | map({name: .})), author: {login: $a}, createdAt: "2026-11-01T00:00:00Z"}'
}
elsewhere() { iss "$1" "" other; } # an open issue by another author: never a candidate, never in the factory
issues() { printf '%s\n' "$@" | jq -s . >"$FIX/open.json"; }
subs() { printf '%s\n' "$1" >"$FIX/subs.json"; }
close_issue() { jq --argjson n "$1" 'map(select(.number != $n))' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"; }
installed() { printf '%s\n' "$1" >"$FIX/VERSION"; } # installed <version>: the content of the installed VERSION file
running() { # running <issue>...: a factory run of each is in progress (the only runs)
  printf '%s\n' "$@" | jq -s 'to_entries | map({databaseId: (.key + 1), displayTitle: "factory #\(.value)", status: "in_progress",
    conclusion: null, createdAt: "2026-11-01T00:00:00Z", updatedAt: "2026-11-01T00:00:00Z"})' >"$FIX/runs.json"
}
comment() { # comment <created at> <body lines>...: one comment of the owner's token, as JSON
  jq -nc --arg at "$1" --arg b "$(printf '%s\n' "${@:2}")" '{user: {login: "owner"}, body: $b, created_at: $at}'
}
comments() { local n=$1; shift; printf '%s\n' "$@" | jq -s . >"$FIX/comments-$n.json"; } # comments <n> <comment JSON>...
stop_c() { # stop_c <at> <marker JSON>: the stop comment of a factory run
  comment "$1" '<!-- agent-factory -->' "<!-- factory-stop $2 -->" 'The run stopped.'
}
wait_marker() { echo "{\"reason\":\"${2:-waiting-issue}\",\"stage\":\"implement\",\"round\":1,\"waiting_on\":$1}"; } # wait_marker <n> [reason]
waits() { # waits <issue> <waited for> [reason]: the issue's last stop waits for that issue (waiting-issue by default)
  comments "$1" "$(stop_c 2026-11-01T00:00:00Z "$(wait_marker "$2" "${3:-}")")"
}
WAITING=type:use-case,factory:waiting
# An update retry due: #n stopped at merge/1 and the supervisor gave up under 1.4.0; the fixture installs 1.6.0.
update_due() {
  comments "$1" "$(stop_c 2026-11-01T00:00:00Z '{"reason":"merge-failed","stage":"merge","round":1,"version":"1.4.0"}')" \
    "$(comment 2026-11-01T01:00:00Z '<!-- agent-factory -->' \
      '<!-- factory-supervisor {"action":"give-up","reason":"merge-failed","progress":"merge/1","version":"1.4.0"} -->' 'The supervisor stops retrying.')"
  installed 1.6.0
}
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $FIX/out, exit code in $FIX/rc
  : >"$FIX/calls"
  rm -f "$FIX"/posted/*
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
# The issues dispatched in the last pass (launches and update retries), with the issue number as input.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$FIX/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
# The issues resumed in the last pass: a relaunch comment of the supervisor posted on them, ascending.
resumed() {
  local f
  for f in "$FIX"/posted/*; do [ -f "$f" ] && grep -qF '"action":"relaunch"' "$f" && echo "${f##*-}"; done | sort -n | tr '\n' ' ' | sed 's/ $//'
}
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
launched_is() { [ "$(launched)" = "$1" ] || echo "dispatched '$(launched)', expected '$1'"; }
resumed_is() { [ "$(resumed)" = "$1" ] || printf "resumed '%s', expected '%s'; the summary:\n%s\n" "$(resumed)" "$1" "$(cat "$FIX/out")"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on() { # writes_on <number>...: the write calls that name one of these issues
  local re
  re=$(IFS='|'; echo "$*")
  writes | grep -wE "$re" | sed 's/^/write call: /'
}
retry_posted() { # retry_posted <n>: the number of update-retry comments posted on #n in the last pass
  local f c=0
  for f in "$FIX"/posted/*-"$1"; do [ -f "$f" ] && grep -qF '"action":"update-retry"' "$f" && c=$((c + 1)); done
  echo "$c"
}
no_retry_on() { [ "$(retry_posted "$1")" = 0 ] || echo "#$1 got an update-retry comment"; }
line_of() { grep -E "^#$1${TAB}" "$FIX/out"; } # the decision lines of issue #n
has_line() { # has_line <n> <text>: a decision line of #n contains the text
  line_of "$1" | grep -qF -- "$2" || printf 'no summary line of #%s with "%s"; the summary:\n%s\n' "$1" "$2" "$(cat "$FIX/out")"
}
is_free() { has_line "$1" "${TAB}free${TAB}"; }
queue_has() { grep -E '^queue:' "$FIX/out" | grep -qF -- "$1" || printf 'the queue line does not show "%s": %s\n' "$1" "$(grep -E '^queue:' "$FIX/out")"; }

echo "an issue that waits for an open issue takes no place"
# #20 waits for open #10 (opened by someone else, so never a candidate); #30 is ready.
fx_001() {
  new_fixture
  issues "$(elsewhere 10)" "$(iss 20 "$WAITING")" "$(iss 30 type:use-case)"
  waits 20 10
}
fx_001
MAX=1 pass
p=""
add exit_ok
add queue_has 'queue: 0 of 1 in development'
add is_free 20
add has_line 20 'waiting for #10'
add launched_is 30
add writes_on 20
expect "TC-001 with FACTORY_MAX_ACTIVE=1 and #20 waiting for open #10, the queue reads 0 of 1, #20 is free and waits for #10, #30 is launched" "$p"

# A chain: #21 waits for #20, which waits for open #10.
fx_002() {
  new_fixture
  issues "$(elsewhere 10)" "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")"
  waits 20 10
  waits 21 20
}
fx_002
MAX=2 pass
p=""
add exit_ok
add queue_has 'queue: 0 of 2 in development'
add is_free 20
add is_free 21
add has_line 20 'waiting for #10'
add has_line 21 'waiting for #20'
add resumed_is ''
expect "TC-002 a chain of waits (#21 on #20, #20 on open #10) takes no place: 0 of 2, both free, nothing resumed" "$p"

new_fixture
issues "$(elsewhere 40)" "$(iss 22 "$WAITING")" "$(iss 23 type:use-case,factory:implement)"
waits 22 40 base-bug
running 23
MAX=2 pass
p=""
add exit_ok
add queue_has 'queue: 1 of 2 in development'
add is_free 22
add has_line 22 'waiting for #40'
expect "TC-003 a base-bug stop on #22 naming open #40 takes no place: with #23 running the queue reads 1 of 2" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 30 type:use-case)"
waits 20 10
touch "$FIX/view-fail-10"
MAX=1 pass
p=""
add exit_ok
add is_free 20
add has_line 20 'waiting for #10'
add resumed_is ''
add writes_on 20
add queue_has 'queue: 0 of 1 in development'
add launched_is 30
expect "TC-004 when the state of #10 cannot be read, #20 is treated as waiting: free, not resumed or commented, 0 of 1, #30 launched" "$p"

new_fixture
issues "$(elsewhere 10)" "$(iss 20 "$WAITING")" "$(iss 30 type:use-case)"
comments 20 "$(stop_c 2026-11-01T00:00:00Z "$(wait_marker 10)")" "$(comment 2026-11-01T02:00:00Z 'Go on, please.')"
MAX=1 pass
p=""
add exit_ok
add queue_has 'queue: 1 of 1 in development'
add has_line 20 "${TAB}busy${TAB}"
add resumed_is 20
grep -qF '"reason":"owner-comment"' "$FIX"/posted/*-20 2>/dev/null || p+="the comment posted on #20 is not an owner-comment relaunch"$'\n'
add launched_is ''
expect "TC-005 an owner comment after #20's wait stop: #20 keeps its place (1 of 1) and is relaunched for the owner comment" "$p"

new_fixture
issues "$(elsewhere 10)" "$(elsewhere 99)" "$(iss 20 "$WAITING")" "$(iss 30 type:use-case owner $'## Blocked by\n\n- #99')" "$(iss 31 type:use-case)"
waits 20 10
MAX=1 pass
p=""
add exit_ok
add launched_is 31
add has_line 30 'blocked by #99'
expect "TC-006 the place #20 leaves goes to a ready issue: #31 is launched, #30 blocked by open #99 is not" "$p"

new_fixture
issues "$(elsewhere 10)" "$(iss 20 "$WAITING")" "$(iss 30 type:use-case,factory:implement)" "$(iss 31 type:use-case)"
waits 20 10
running 30
MAX=1 pass
p=""
add exit_ok
add queue_has 'queue: 1 of 1 in development'
add is_free 20
add launched_is ''
expect "TC-007 with #30 running and #20 waiting for open #10, the queue reads 1 of 1 and nothing is launched" "$p"

# Base bug #40 of AI request #90, never launched; every issue in the factory waits for it.
new_fixture
issues "$(iss 90 type:ai-request,priority:must)" "$(iss 40 base-bug,type:technical)" "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")"
subs '{"90": [40]}'
waits 20 40 base-bug
waits 21 40 base-bug
MAX=1 pass
p=""
add exit_ok
add launched_is 40
add resumed_is ''
expect "TC-008 when every issue in the factory waits for base bug #40, never launched, #40 is launched and the waiting issues are not" "$p"

echo "an issue whose wait has ended resumes into a free place"
new_fixture
issues "$(iss 20 "$WAITING")"
waits 20 10
MAX=1 pass
p=""
add exit_ok
add resumed_is 20
add queue_has 'queue: 1 of 1 in development'
expect "TC-009 #10 closed and nothing running: #20 is resumed and counts, 1 of 1" "$p"

# #10 is closed, #20 waited for it, #30 runs, #31 is ready.
fx_010() {
  new_fixture
  issues "$(iss 20 "$WAITING")" "$(iss 30 type:use-case,factory:implement)" "$(iss 31 type:use-case)"
  waits 20 10
  running 30
}
fx_010
MAX=1 pass
p=""
add exit_ok
add resumed_is ''
add writes_on 20
add is_free 20
add has_line 20 'waiting for a place'
add has_line 20 '#10'
add queue_has 'queue: 1 of 1 in development'
expect "TC-010 pass 1 with #30 running: #20 is not resumed, nothing is written on it, its line is free, waits for a place and names #10" "$p"
close_issue 30
echo '[]' >"$FIX/runs.json"
MAX=1 pass
p=""
add exit_ok
add resumed_is 20
add launched_is ''
expect "TC-010 pass 2 once #30 has ended: #20 is resumed and no new issue is launched" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" "$(iss 22 "$WAITING")" "$(iss 23 type:use-case,factory:implement)"
waits 20 10
waits 21 10
waits 22 10
running 23
MAX=2 pass
p=""
add exit_ok
add resumed_is 20
add has_line 21 'waiting for a place'
add has_line 22 'waiting for a place'
add queue_has 'queue: 2 of 2 in development'
expect "TC-011 three ended waits and one free place of 2: only #20, the lowest number, is resumed; 2 of 2" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 23 type:use-case,factory:implement)" "$(iss 24 type:use-case,factory:waiting-limit)"
waits 20 10
comments 24 "$(stop_c 2026-11-01T00:00:00Z "{\"reason\":\"usage-limit\",\"stage\":\"implement\",\"round\":1,\"resets_at\":\"$(date -u -d '+2 hours' +%Y-%m-%dT%H:%M:%SZ)\"}")"
running 23
MAX=3 pass
p=""
add exit_ok
add resumed_is ''
add writes_on 20
add is_free 20
expect "TC-012 one place free of 3 (#23 running, #24 waiting for the usage limit): #20 is not resumed while the usage limit is waited for" "$p"

echo "ended waits first, then update retries, then new issues"
new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 25 type:use-case,factory:needs-human)"
waits 20 10
update_due 25
MAX=1 pass
p=""
add exit_ok
add resumed_is 20
add no_retry_on 25
add launched_is ''
add has_line 25 'waiting for a place'
expect "TC-013 one free place, #20's wait ended and #25 due an update retry: #20 is resumed, #25 waits for a place" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 25 type:use-case,factory:needs-human)" "$(iss 30 type:use-case)"
waits 20 10
update_due 25
MAX=2 pass
p=""
add exit_ok
add resumed_is 20
add launched_is 25
expect "TC-014 two free places: #20 (ended wait) and #25 (update retry) start, #30 (new) does not" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 30 type:use-case)"
waits 20 10
MAX=1 pass
p=""
add exit_ok
add resumed_is 20
add launched_is ''
expect "TC-015 one free place, #20's wait ended and #30 ready: #20 is resumed and #30 is not launched" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" "$(iss 25 type:use-case,factory:needs-human)" "$(iss 30 type:use-case)"
waits 20 10
waits 21 10
update_due 25
MAX=2 pass
p=""
add exit_ok
add resumed_is '20 21'
add no_retry_on 25
add launched_is ''
expect "TC-016 two free places, #20 and #21 whose waits ended: both are resumed, neither #25 (update retry) nor #30 (new) starts" "$p"

echo "ended waits by request priority, then number"
# Request #100 (should) holds #20, request #101 (must) holds #21; both waited for #10, now closed.
fx_017() {
  new_fixture
  issues "$(iss 100 type:request,priority:should)" "$(iss 101 type:request,priority:must)" "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" \
    "$(iss 30 type:use-case)"
  subs '{"100": [20], "101": [21]}'
  waits 20 10
  waits 21 10
}
fx_017
MAX=1 pass
p=""
add exit_ok
add resumed_is 21
add has_line 20 'waiting for a place'
add has_line 20 '#10'
add writes_on 20
add launched_is ''
expect "TC-017 #20 (should) and #21 (must) waited for closed #10, one place: #21 is resumed, #20 waits for a place with no comment, nothing launched" "$p"

new_fixture
issues "$(iss 100 type:request,priority:must)" "$(iss 101 type:request,priority:should)" "$(iss 102 type:request,priority:could)" \
  "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" "$(iss 22 "$WAITING")" "$(iss 23 "$WAITING")"
subs '{"100": [23], "101": [22], "102": [21]}'
for n in 20 21 22 23; do waits "$n" 10; done
p=""
order=()
for i in 1 2 3 4; do
  MAX=1 pass
  add exit_ok
  r=$(resumed)
  order+=("${r:-none}")
  [ -z "$r" ] || [[ $r == *' '* ]] || close_issue "$r"
done
[ "${order[*]}" = "23 22 21 20" ] || p+="resumed pass after pass: '${order[*]}', expected '23 22 21 20'"$'\n'
expect "TC-018 ended waits resume by request priority: must #23, should #22, could #21, then #20 of no request" "$p"

new_fixture
issues "$(iss 100 type:request,priority:should)" "$(iss 25 "$WAITING")" "$(iss 24 "$WAITING")"
subs '{"100": [25, 24]}'
waits 25 10
waits 24 10
MAX=1 pass
p=""
add exit_ok
add resumed_is 24
expect "TC-019 #25 and #24 of the same priority: #24, the lowest number, is resumed" "$p"

# Request #100 (must) is in focus with ready #30; #20 of request #101 (should) waited for closed #10.
new_fixture
issues "$(iss 100 type:request,priority:must)" "$(iss 101 type:request,priority:should)" "$(iss 30 type:use-case)" "$(iss 20 "$WAITING")"
subs '{"100": [30], "101": [20]}'
waits 20 10
MAX=1 pass
p=""
add exit_ok
add resumed_is 20
add launched_is ''
expect "TC-020 the request in focus does not hold back #20 of another request: #20 is resumed, #30 of the request in focus is not launched" "$p"

echo "an ended wait without a place writes nothing"
new_fixture
issues "$(iss 20 type:use-case,factory:implement)" "$(iss 30 type:use-case,factory:implement)"
waits 20 10
running 30
MAX=1 pass
p=""
add exit_ok
add writes_on 20
add is_free 20
expect "TC-021 an ended wait #20 without a place: no comment, no issue edit, no label call for #20; its line is free" "$p"

fx_010
p=""
for i in 1 2 3; do
  MAX=1 pass
  add exit_ok
  o=$(has_line 20 'waiting for a place')
  [ -z "$o" ] || p+="pass $i: $o"$'\n'
  w=$(writes_on 20)
  [ -z "$w" ] || p+="pass $i: $w"$'\n'
done
close_issue 30
echo '[]' >"$FIX/runs.json"
MAX=1 pass
add exit_ok
add resumed_is 20
expect "TC-022 three passes with the place taken list #20 as waiting for a place and write nothing; the first pass with a free place resumes it" "$p"

echo "FACTORY_MAX_ACTIVE=0"
fx_023() {
  new_fixture
  issues "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" "$(iss 25 type:use-case,factory:needs-human)" "$(iss 30 type:use-case)"
  waits 20 10
  waits 21 10
  update_due 25
}
fx_023
MAX=0 pass
p=""
add exit_ok
add resumed_is '20 21'
add no_retry_on 25
add launched_is ''
expect "TC-023 with FACTORY_MAX_ACTIVE=0, #20 and #21 whose waits ended are both resumed; #25 and #30 do not start" "$p"

new_fixture
issues "$(elsewhere 10)" "$(iss 20 "$WAITING")"
waits 20 10
MAX=0 pass
p=""
add exit_ok
add resumed_is ''
add is_free 20
add has_line 20 'waiting for #10'
expect "TC-024 with FACTORY_MAX_ACTIVE=0, #20 waiting for open #10 is not resumed and is free" "$p"

new_fixture
issues "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" "$(iss 22 "$WAITING")" "$(iss 23 "$WAITING")" "$(iss 24 "$WAITING")"
for n in 20 21 22 23 24; do waits "$n" 10; done
MAX=0 pass
p=""
add exit_ok
add resumed_is '20 21 22 23 24'
expect "TC-025 with FACTORY_MAX_ACTIVE=0, five ended waits are all resumed" "$p"

echo "a resumed issue that waits again gives its place back"
new_fixture
issues "$(elsewhere 11)" "$(iss 20 "$WAITING")" "$(iss 30 type:use-case)"
comments 20 "$(stop_c 2026-11-01T00:00:00Z "$(wait_marker 10)")" \
  "$(comment 2026-11-01T02:00:00Z '<!-- factory-supervisor {"action":"relaunch","reason":"waiting-issue","progress":"implement/1","counted":true,"attempt":1} -->' 'Resumed.')" \
  "$(stop_c 2026-11-02T01:00:00Z "$(wait_marker 11)")"
jq -nc '[{databaseId: 1, displayTitle: "factory #20", status: "completed", conclusion: "success",
  createdAt: "2026-11-02T00:05:00Z", updatedAt: "2026-11-02T01:00:00Z"}]' >"$FIX/runs.json"
MAX=1 pass
p=""
add exit_ok
add is_free 20
add has_line 20 'waiting for #11'
add queue_has 'queue: 0 of 1 in development'
add launched_is 30
expect "TC-026 #20 resumed after #10 closed and stopped again on open #11: free, 0 of 1, #30 is launched" "$p"

echo "other relaunches, runs by hand and owner stops are unchanged"
new_fixture
issues "$(iss 20 type:use-case,factory:waiting-limit)" "$(iss 21 type:use-case,factory:failed)" "$(iss 22 type:use-case,factory:needs-input)" \
  "$(iss 30 type:use-case)"
comments 20 "$(stop_c 2026-11-01T00:00:00Z '{"reason":"usage-limit","stage":"implement","round":1,"resets_at":"2026-11-01T00:30:00Z"}')"
comments 21 "$(stop_c 2026-11-01T00:00:00Z '{"reason":"error","stage":"implement","round":1}')"
comments 22 "$(stop_c 2026-11-01T00:00:00Z '{"reason":"questions","stage":"spec","round":0}')" "$(comment 2026-11-01T02:00:00Z 'Here are the answers.')"
MAX=1 pass
p=""
add exit_ok
add resumed_is '20 21 22'
add queue_has 'queue: 3 of 1 in development'
add launched_is ''
expect "TC-027 a usage-limit, an error and an owner-comment relaunch each keep their place: all three resumed, 3 of 1, nothing launched" "$p"

p=""
o=$(grep -lE 'FACTORY_MAX_ACTIVE' core/bin/* | grep -vxF core/bin/supervisor.mjs)
[ -z "$o" ] || p+="scripts other than the supervisor read FACTORY_MAX_ACTIVE: $o"$'\n'
grep -qE 'FACTORY_MAX_ACTIVE' core/bin/supervisor.mjs || p+="the supervisor does not read FACTORY_MAX_ACTIVE"$'\n'
expect "TC-028 a run started by hand (factory run <n>) ignores the places: only the supervisor reads FACTORY_MAX_ACTIVE" "$p"

new_fixture
issues "$(iss 20 type:use-case,factory:needs-input)" "$(iss 30 type:use-case)"
comments 20 "$(stop_c 2026-11-01T00:00:00Z '{"reason":"questions","stage":"spec","round":0}')"
MAX=1 pass
p=""
add exit_ok
add queue_has 'queue: 0 of 1 in development'
add is_free 20
add launched_is 30
expect "TC-029 an issue stopped for the owner takes no place, as before: 0 of 1" "$p"

echo "--dry-run"
# same_as_real: a dry run, then a real pass, on the current fixture; prints the dry run's writes and any difference
# between their summaries (the first line, with the time, the dry-run mark and the probe, aside).
same_as_real() {
  local dry real w
  pass --dry-run
  exit_ok
  w=$(writes)
  [ -z "$w" ] || printf 'the dry run wrote to GitHub:\n%s\n' "$w"
  dry=$(tail -n +2 "$FIX/out")
  cp "$FIX/out" "$FIX/out.dry"
  pass
  exit_ok
  real=$(tail -n +2 "$FIX/out")
  [ "$dry" = "$real" ] || printf 'the dry run printed:\n%s\nthe real pass printed:\n%s\n' "$dry" "$real"
}
p=""
fx_001
o=$(MAX=1 same_as_real)
[ -z "$o" ] || p+="fixture of TC-001: $o"$'\n'
fx_010
o=$(MAX=1 same_as_real)
[ -z "$o" ] || p+="fixture of TC-010: $o"$'\n'
fx_017
o=$(MAX=1 same_as_real)
[ -z "$o" ] || p+="fixture of TC-017: $o"$'\n'
grep -qE "^#21${TAB}relaunch${TAB}" "$FIX/out.dry" || p+="the dry run of TC-017 does not show #21 as to be resumed:"$'\n'"$(cat "$FIX/out.dry")"$'\n'
fx_023
o=$(MAX=0 same_as_real)
[ -z "$o" ] || p+="fixture of TC-023: $o"$'\n'
expect "TC-030 --dry-run prints the same lines and queue line as a real pass (TC-001, TC-010, TC-017, TC-023 fixtures) and writes nothing" "$p"

fx_002
MAX=2 pass --dry-run
p=""
add exit_ok
add is_free 20
add is_free 21
add queue_has 'queue: 0 of 2 in development'
add no_writes
expect "TC-031 --dry-run on the chain #21 → #20 → open #10 shows both free, 0 of 2, and writes nothing" "$p"

echo "documentation"
section=$(awk '/^## Supervisor and repair/ {on = 1; next} on && /^## / {exit} on' core/docs/WORKFLOW.md)
p=""
[ -n "$section" ] || p+="core/docs/WORKFLOW.md has no section ## Supervisor and repair"$'\n'
grep -iE 'no place|frees its place|leaves its place' <<<"$section" | grep -iE 'another issue' | grep -qiE 'base[ -]bug' ||
  p+="no paragraph of the section says an issue that waits for another issue or a base bug takes no place"$'\n'
grep -iE 'another issue|wait (has )?ended|waited for' <<<"$section" | grep -iE 'place is free|free place|place frees|place becomes free' |
  grep -iE 'update retr' | grep -iE 'new issue' | grep -iE 'priority' | grep -qiE 'lowest number' ||
  p+="no paragraph says it resumes when the issue is closed and a place is free, before update retries and new issues, by priority then lowest number"$'\n'
grep -iE 'FACTORY_MAX_ACTIVE=0[^.]*resum|resum[^.]*FACTORY_MAX_ACTIVE=0' <<<"$section" |
  grep -qiE 'nothing new|no new|launch(es)? nothing|nothing (else )?(is )?(launched|started)|stops only the launches' ||
  p+="no sentence says that with FACTORY_MAX_ACTIVE=0 every such issue is still resumed and nothing new starts"$'\n'
expect "TC-032 WORKFLOW.md, Supervisor and repair: a waiting issue takes no place; it resumes into a free place, first, by priority; 0 still resumes it" "$p"

p=""
for reason in waiting-issue base-bug; do
  row=$(grep -E "^\|.*\| \`$reason\` \|" docs/OPERATING.md)
  [ -n "$row" ] || { p+="docs/OPERATING.md has no row for \`$reason\`"$'\n'; continue; }
  grep -qiE 'no place|frees its place|leaves its place' <<<"$row" || p+="the \`$reason\` row does not say the issue takes no place: $row"$'\n'
  grep -qiE 'place is free|free place|place frees|place becomes free' <<<"$row" || p+="the \`$reason\` row does not say it resumes when a place is free: $row"$'\n'
done
supervisor=$(awk '/^## The supervisor/ {on = 1; next} on && /^## / {exit} on' docs/OPERATING.md)
grep -F 'FACTORY_MAX_ACTIVE' <<<"$supervisor" | grep -iE 'wait' | grep -qiE 'no place|frees its place|leaves its place|do(es)? not count' ||
  p+="the FACTORY_MAX_ACTIVE text of The supervisor does not say a waiting issue takes no place"$'\n'
# shellcheck disable=SC2016 # the backticks are Markdown
row0=$(grep -E '^\| `FACTORY_MAX_ACTIVE=0` \|' <<<"$supervisor")
grep -iE 'wait' <<<"$row0" | grep -qiE 'resum' || p+="the FACTORY_MAX_ACTIVE=0 row does not say a waiting issue is still resumed: $row0"$'\n'
expect "TC-033 OPERATING.md: the waiting-issue and base-bug rows and the FACTORY_MAX_ACTIVE text say a waiting issue takes no place, resumes when a place is free, and 0 still resumes it" "$p"

giving=$(awk '/^## Giving it work/ {on = 1; next} on && /^## / {exit} on' docs/OPERATING.md)
p=""
! grep -qiF 'When the queue locks itself' <<<"$giving" || p+="Giving it work still has the entry \"When the queue locks itself\""$'\n'
for entry in '**One issue, one pull request.**' '**Priority**' '**Launching**' '**Launch one by hand**' '**One request at a time**' \
  '**Keep one out**' '**Why an issue waits**'; do
  grep -qF -- "$entry" <<<"$giving" || p+="Giving it work lost its entry $entry"$'\n'
done
expect "TC-034 OPERATING.md, Giving it work: no entry \"When the queue locks itself\", the other entries remain" "$p"

p=""
# shellcheck disable=SC2016 # the backticks are Markdown
row=$(grep -E '^\| `FACTORY_MAX_ACTIVE` \|' docs/GITHUB.md)
[ -n "$row" ] || p+="docs/GITHUB.md has no FACTORY_MAX_ACTIVE row"$'\n'
grep -qiE 'wait(s|ing)? for (another|an) issue' <<<"$row" || p+="the row does not name the issues that wait for another issue: $row"$'\n'
grep -qiE "not count|don't count|not counted|no place" <<<"$row" || p+="the row does not say they do not count: $row"$'\n'
expect "TC-035 GITHUB.md, the FACTORY_MAX_ACTIVE row says issues that wait for another issue do not count" "$p"

header=$(awk '!/^(\/\/|#!)/ {exit} {sub(/^\/\/ ?/, ""); print}' core/bin/supervisor.mjs | tr '\n' ' ' | tr -s ' ')
p=""
grep -qiE 'another issue[^.]*(holds|takes) no place|(holds|takes) no place[^.]*another issue' <<<"$header" ||
  p+="the header comment does not say an issue that waits for another issue holds no place"$'\n'
grep -qiE 'in development' <<<"$header" || p+="the header comment no longer defines \"in development\""$'\n'
expect "TC-036 the header comment of supervisor.mjs says an issue that waits for another issue holds no place in development" "$p"

# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE="An issue that waits for another issue, or for a base bug, no longer takes a place in development, so it cannot stop the queue. It resumes when that issue closes and a place is free, before new work; with \`FACTORY_MAX_ACTIVE=0\` it still resumes."
p=""
frags=()
for f in changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$SENTENCE" "$f" && frags+=("$f")
done
[ "${#frags[@]}" -gt 0 ] || grep -qF -- "$SENTENCE" CHANGELOG.md || p+="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"$'\n'
for f in "${frags[@]}"; do o=$(tools/release.sh check "$f") || p+="$o"$'\n'; done
expect "TC-037 the changelog says a waiting issue no longer takes a place and resumes before new work, in a well-formed fragment" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
