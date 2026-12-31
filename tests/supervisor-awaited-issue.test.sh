#!/usr/bin/env bash
# The issue that stopped issues wait for is launched first (#275): core/bin/supervisor.mjs run as a process, one pass per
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
# it is closed), runs.json (factory runs), subs.json ({"<issue>": [its sub-issues]}, which also gives each issue's
# parent; a sub-issue's state is open when it is in open.json), comments-<n>.json (the comments of #n, as the REST API
# gives them). A comment posted on #n is appended to comments-<n>.json and its body kept in posted/<time>-<n>. A file
# fail-<n> makes every read of #n fail (its state, its sub-issues, its dependencies) as GitHub does when it errs;
# subs-fail-<n> makes only the read of #n's sub-issues fail. Every call is logged, one line, to $FAKE_FIX/calls.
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
    [ ! -e "$fix/fail-$3" ] || { echo 'HTTP 502: Bad Gateway' >&2; exit 1; }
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
    */parent) ;;
    repos/o/r/issues/*) [ ! -e "$fix/fail-$n" ] || { echo 'HTTP 502: Bad Gateway' >&2; exit 1; } ;;
  esac
  case $path in
    */comments\?*) if [ -f "$fix/comments-$n.json" ]; then cat "$fix/comments-$n.json"; else echo '[]'; fi ;;
    */events\?*) echo '[]' ;;
    */dependencies/blocked_by) echo '[]' ;;
    */parent)
      p=$(jq -r --argjson n "$n" 'first(to_entries[] | select(.value | index($n) != null) | .key) // empty' "$fix/subs.json")
      [ -n "$p" ] || { echo 'Not Found' >&2; exit 1; }
      echo "{\"number\": $p}" ;;
    */sub_issues\?*)
      [ ! -e "$fix/subs-fail-$n" ] || { echo 'HTTP 502: Bad Gateway' >&2; exit 1; }
      jq --arg r "$n" --slurpfile o "$fix/open.json" \
        '(.[$r] // []) | map(. as $s | {number: $s, state: (if any($o[0][]; .number == $s) then "open" else "closed" end)})' "$fix/subs.json" ;;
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
more() { jq --argjson i "$1" '. + [$i]' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"; } # more <issue JSON>
subs() { printf '%s\n' "$1" >"$FIX/subs.json"; }
more_subs() { jq --argjson s "$1" '. + $s' "$FIX/subs.json" >"$FIX/s.json" && mv "$FIX/s.json" "$FIX/subs.json"; }
close_issue() { jq --argjson n "$1" 'map(select(.number != $n))' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"; }
set_labels() { # set_labels <n> <labels, comma-separated>: the labels of open #n become these
  jq --argjson n "$1" --arg l "$2" 'map(if .number == $n then .labels = ($l | split(",") | map(select(length > 0)) | map({name: .})) else . end)' \
    "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"
}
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
asks() { comments "$1" "$(stop_c 2026-11-01T00:00:00Z '{"reason":"questions","stage":"spec","round":0}')"; } # asks <n>: stopped for the owner
WAITING=type:use-case,factory:waiting
ASKING=type:use-case,factory:needs-input
# An update retry due: #n stopped at merge/1 and the supervisor gave up under 1.4.0; the fixture installs 1.6.0.
update_due() {
  comments "$1" "$(stop_c 2026-11-01T00:00:00Z '{"reason":"merge-failed","stage":"merge","round":1,"version":"1.4.0"}')" \
    "$(comment 2026-11-01T01:00:00Z '<!-- agent-factory -->' \
      '<!-- factory-supervisor {"action":"give-up","reason":"merge-failed","progress":"merge/1","version":"1.4.0"} -->' 'The supervisor stops retrying.')"
  installed 1.6.0
}
# pass [--dry-run]: one supervisor pass with MAX places (1 by default) and FACTORY_QUEUE_BY_REQUEST=$BYREQ (unset by
# default); stdout in $FIX/out, exit code in $FIX/rc.
pass() {
  : >"$FIX/calls"
  rm -f "$FIX"/posted/*
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    FACTORY_QUEUE_BY_REQUEST="${BYREQ:-}" FACTORY_VERSION_FILE="$FIX/VERSION" node "$ROOT/core/bin/supervisor.mjs" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
writes() { grep -E '^(issue (comment|edit|close|create)|label create|workflow run)( |$)' "$FIX/calls"; }
# The issues dispatched in the last pass (launches and update retries), in the order of the calls.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$FIX/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
# The issues resumed in the last pass: a relaunch comment of the supervisor posted on them, ascending.
resumed() {
  local f
  for f in "$FIX"/posted/*; do [ -f "$f" ] && grep -qF '"action":"relaunch"' "$f" && echo "${f##*-}"; done | sort -n | tr '\n' ' ' | sed 's/ $//'
}
# The issues of the summary's launch lines, in their order.
launch_lines() { grep -E "^#[0-9]+${TAB}launch${TAB}" "$FIX/out" | cut -f1 | tr -d '#' | tr '\n' ' ' | sed 's/ $//'; }
summary() { printf 'the summary:\n%s\n' "$(cat "$FIX/out")"; }
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
launched_is() { [ "$(launched)" = "$1" ] || { echo "dispatched '$(launched)', expected '$1'"; summary; }; }
launch_lines_are() { [ "$(launch_lines)" = "$1" ] || { echo "launch lines '$(launch_lines)', expected '$1'"; summary; }; }
resumed_is() { [ "$(resumed)" = "$1" ] || { echo "resumed '$(resumed)', expected '$1'"; summary; }; }
not_dispatched() { [[ " $(launched) " != *" $1 "* ]] || echo "#$1 was dispatched"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on() { # writes_on <number>...: the write calls that name one of these issues
  local re
  re=$(IFS='|'; echo "$*")
  writes | grep -wE "$re" | sed 's/^/write call: /'
}
line_of() { grep -E "^#$1${TAB}" "$FIX/out"; } # the summary lines of issue #n
has_line() { # has_line <n> <text>: a summary line of #n contains the text
  line_of "$1" | grep -qF -- "$2" || { printf 'no summary line of #%s with "%s"; ' "$1" "$2"; summary; }
}
no_line_with() { # no_line_with <n> <text>: no summary line of #n contains the text
  ! line_of "$1" | grep -qF -- "$2" || printf 'a summary line of #%s has "%s": %s\n' "$1" "$2" "$(line_of "$1" | grep -F -- "$2")"
}
line_is() { grep -qxF -- "$1" "$FIX/out" || { printf 'no summary line "%s"; ' "$1"; summary; }; } # one whole line of the summary
summary_has() { grep -qF -- "$1" "$FIX/out" || { printf 'the summary has no "%s"; ' "$1"; summary; }; }
nothing_awaited() { ! grep -qF 'wait for it' "$FIX/out" || printf 'lines name issues waiting:\n%s\n' "$(grep -F 'wait for it' "$FIX/out")"; }
queue_has() { grep -E '^queue:' "$FIX/out" | grep -qF -- "$1" || printf 'the queue line does not show "%s": %s\n' "$1" "$(grep -E '^queue:' "$FIX/out")"; }
posted_on() { local f; for f in "$FIX"/posted/*-"$1"; do [ -f "$f" ] && cat "$f"; done; } # the comments posted on #n in the last pass
comment_has() { # comment_has <n> <text>: a comment posted on #n in the last pass contains the text
  posted_on "$1" | grep -qF -- "$2" || printf 'no comment posted on #%s with "%s"; posted:\n%s\n' "$1" "$2" "$(posted_on "$1")"
}

# Fixture F1: #229 waits for #228 (waiting-issue), #228 waits for #151, an issue of request #281 the factory split by
# component (factory:split, the stage label stage_split sets; no run, no stop), whose only open sub-issue is #242, never
# launched. Request #140 (must) owns #228, #229 and ready #230.
# f1 [priority labels of #281, comma-separated: priority:could by default, "" for none] [more labels of #242] [author of
# #242] [body of #242]
f1() {
  local prio=${1-priority:could} lab=${2:-} author=${3:-owner} body=${4:-}
  new_fixture
  issues "$(iss 140 type:request,priority:must)" "$(iss 281 "type:request${prio:+,$prio}")" "$(iss 228 "$WAITING")" \
    "$(iss 229 "$WAITING")" "$(iss 151 type:use-case,factory:split)" "$(iss 242 "type:use-case${lab:+,$lab}" "$author" "$body")" \
    "$(iss 230 type:use-case)"
  subs '{"140": [228, 229, 230], "281": [151], "151": [242]}'
  waits 228 151
  waits 229 228
}
HELD_LINE="#242${TAB}not launched${TAB}label factory-hold; #228, #229 wait for it"
held() { line_is "#242${TAB}not launched${TAB}$1; #228, #229 wait for it"; } # held <reason>: #242's line with its waiters

echo "the issue that stopped issues wait for is launched first"
f1
MAX=1 pass
p=""
add exit_ok
add launched_is 242
add not_dispatched 230
add comment_has 242 '#228'
add comment_has 242 '#229'
add no_line_with 242 'comes first'
expect "TC-001 F1 (#151 labelled factory:split), #242 of a could request out of focus, one place: #242 is launched, its comment names #228 and #229, #230 is not launched" "$p"

# #229 waits for #228, #228 waits for #243 of request #281, never launched, no split issue.
new_fixture
issues "$(iss 140 type:request,priority:must)" "$(iss 281 type:request,priority:could)" "$(iss 228 "$WAITING")" "$(iss 229 "$WAITING")" \
  "$(iss 243 type:use-case)" "$(iss 230 type:use-case)"
subs '{"140": [228, 229, 230], "281": [243]}'
waits 228 243
waits 229 228
MAX=1 pass
p=""
add exit_ok
add launched_is 243
expect "TC-002 a chain #229 → #228 → never-launched #243: #243 is launched, #230 is not" "$p"

new_fixture
issues "$(iss 140 type:request,priority:must)" "$(iss 281 type:request,priority:could)" "$(iss 228 "$WAITING")" \
  "$(iss 243 type:use-case)" "$(iss 230 type:use-case)"
subs '{"140": [228, 230], "281": [243]}'
waits 228 243 base-bug
MAX=1 pass
p=""
add exit_ok
add launched_is 243
expect "TC-003 #228 stopped with base-bug waiting for never-launched #243: #243 is launched first" "$p"

f1
more "$(iss 243 type:use-case)"
subs '{"140": [228, 229, 230], "281": [151], "151": [242, 243, 244]}'
MAX=2 pass
p=""
add exit_ok
add launched_is '242 243'
add not_dispatched 151
add not_dispatched 244
expect "TC-004 split #151 with open #242, #243 and closed #244, two places: #242 and #243 are launched, #244 and #151 are not" "$p"

# #20 waits for #10, never launched, which is blocked by open #9, never launched. #5 is a ready loose issue, which goes
# before #9 in the ordinary order (same age, lower number).
fx_005() {
  new_fixture
  issues "$(iss 5 type:use-case)" "$(iss 9 "type:use-case${1:+,$1}")" "$(iss 10 type:use-case owner $'## Blocked by\n\n- #9')" "$(iss 20 "$WAITING")"
  waits 20 10
}
fx_005
MAX=1 pass
p=""
add exit_ok
add launched_is 9
add line_is "#10${TAB}not launched${TAB}blocked by #9; #20 wait for it"
add not_dispatched 10
expect "TC-005 #20 waits for #10 blocked by open #9, both never launched: #9 is launched, #10 stays blocked by #9 with #20 waiting" "$p"

fx_005
set_labels 9 "$ASKING"
asks 9
MAX=1 pass
p=""
add exit_ok
add launched_is 5
add line_is "#10${TAB}not launched${TAB}blocked by #9; #20 wait for it"
expect "TC-006 the dependency #9 of awaited #10 is already in the factory: #9 is not launched as awaited, #10 is blocked by #9, #5 goes" "$p"

fx_005 factory-hold
MAX=1 pass
p=""
add exit_ok
add line_is "#9${TAB}not launched${TAB}label factory-hold; #20 wait for it"
add has_line 10 'blocked by #9'
add not_dispatched 9
add launched_is 5
expect "TC-007 the dependency #9 of awaited #10 carries factory-hold: #9 is not launched, its line ends with #20 waiting, #10 stays blocked" "$p"

new_fixture
issues "$(iss 5 type:use-case)" "$(iss 9 type:use-case)" "$(iss 10 type:use-case owner $'## Depends on\n\n- #9')" "$(iss 20 "$WAITING")"
waits 20 10
MAX=1 pass
p=""
add exit_ok
add launched_is 9
expect "TC-008 an awaited issue whose dependency is in a \"Depends on\" section: the dependency #9 is awaited and launched" "$p"

echo "a dependency between unlaunched issues moves nothing"
# Request #140 (must) has ready #32; request #141 (should) has #30 and #31, blocked by #30.
fx_009() {
  new_fixture
  issues "$(iss 140 type:request,priority:must)" "$(iss 141 type:request,priority:should)" "$(iss 30 type:use-case)" \
    "$(iss 31 type:use-case owner $'## Blocked by\n\n- #30')" "$(iss 32 type:use-case)"
  subs '{"140": [32], "141": [30, 31]}'
}
fx_009
MAX=1 pass
p=""
add exit_ok
add launched_is 32
add has_line 30 'request #140 comes first'
add line_is "#31${TAB}not launched${TAB}blocked by #30"
add nothing_awaited
expect "TC-009 #31 blocked by #30, no stopped issue: #32 is launched, #30 keeps its ordinary place (request #140 comes first), nothing awaited" "$p"

fx_009
more "$(iss 25 "$WAITING")"
waits 25 31
MAX=1 pass
p=""
add exit_ok
add launched_is 30
add line_is "#31${TAB}not launched${TAB}blocked by #30; #25 wait for it"
expect "TC-010 the same with #25 in the factory waiting for #31: #30 is launched first, #31 is blocked by #30 with #25 waiting" "$p"

fx_009
more "$(iss 26 "$ASKING")"
comments 26 "$(stop_c 2026-11-01T00:00:00Z '{"reason":"questions","stage":"spec","round":0,"waiting_on":31}')"
MAX=1 pass
p=""
add exit_ok
add launched_is 32
add has_line 30 'request #140 comes first'
add nothing_awaited
expect "TC-011 #26 stopped for the owner (questions) naming #31: nothing is awaited, #32 is launched, #30 keeps its ordinary place" "$p"

fx_009
more "$(iss 26 "$WAITING")"
comments 26 "$(stop_c 2026-11-01T00:00:00Z "$(wait_marker 31)")" "$(comment 2026-11-01T02:00:00Z 'Go on, please.')"
MAX=2 pass
p=""
add exit_ok
add launched_is 32
add has_line 30 'request #140 comes first'
add nothing_awaited
o=$p
# #26 waited for #50, now closed; #50's sub-issue #33 is open, loose, and after #32 in the ordinary order.
fx_009
more "$(iss 26 "$WAITING")"
more "$(iss 33 type:use-case)"
more_subs '{"50": [33]}'
waits 26 50
MAX=2 pass
p=""
add exit_ok
add resumed_is 26
add launched_is 32
add nothing_awaited
expect "TC-012 a waiting stop the owner answered, or whose issue is closed: nothing is awaited through it, the ordinary order holds" "$o$p"

echo "the priority and the focus do not hold an awaited issue back"
f1 priority:could
MAX=1 pass
p=""
add exit_ok
add queue_has '#242 (could), #230 (must)'
add launched_is 242
expect "TC-013 F1 with #242 of a could request and #140 must: the queue line shows #242 before #230, #242 is launched" "$p"

echo "a held awaited issue keeps its reason and names the issues waiting"
f1 priority:could factory-hold
MAX=1 pass
p=""
add exit_ok
add line_is "$HELD_LINE"
add not_dispatched 242
add writes_on 242
expect "TC-014 F1 with #242 held: its line reads \"label factory-hold; #228, #229 wait for it\", it is not launched, nothing is written on it" "$p"

f1 priority:could factory-hold
jq 'reverse' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"
MAX=1 pass
p=""
add exit_ok
add line_is "$HELD_LINE"
expect "TC-015 the same with #229 listed before #228: the line still names #228, #229" "$p"

f1 priority:could factory-hold
close_issue 229
MAX=1 pass
p=""
add exit_ok
add line_is "#242${TAB}not launched${TAB}label factory-hold; #228 wait for it"
expect "TC-016 only #228 waits and #242 is held: the line ends \"; #228 wait for it\"" "$p"

f1 ""
MAX=1 pass
p=""
add exit_ok
add held 'no priority'
add not_dispatched 242
expect "TC-017 #242's request has no priority: not launched, \"no priority; #228, #229 wait for it\"" "$p"

f1 priority:wont
MAX=1 pass
p=""
add exit_ok
add held "priority won't"
add not_dispatched 242
expect "TC-018 #242's request is priority:wont: not launched, \"priority won't; #228, #229 wait for it\"" "$p"

f1 priority:must,priority:could
MAX=1 pass
p=""
add exit_ok
add held 'conflicting priority labels'
add not_dispatched 242
expect "TC-019 #242's request has two priority labels: not launched, \"conflicting priority labels; #228, #229 wait for it\"" "$p"

f1 priority:could question
MAX=1 pass
p=""
add exit_ok
add held 'label question'
add not_dispatched 242
expect "TC-020 #242 carries the excluding label question: not launched, \"label question; #228, #229 wait for it\"" "$p"

f1 priority:could "" stranger
MAX=1 pass
p=""
add exit_ok
add held 'author not trusted'
add not_dispatched 242
expect "TC-021 #242's author is not trusted: not launched, \"author not trusted; #228, #229 wait for it\"" "$p"

f1 priority:could "" owner $'## Blocked by\n\n- #7'
more "$(iss 7 "$ASKING")"
asks 7
MAX=1 pass
p=""
add exit_ok
add held 'blocked by #7'
add not_dispatched 242
expect "TC-022 #242 depends on open #7, in the factory: \"blocked by #7; #228, #229 wait for it\"" "$p"

f1 priority:could factory-hold
MAX=1 pass
set_labels 242 type:use-case
MAX=1 pass
p=""
add exit_ok
add launched_is 242
add comment_has 242 '#228'
add comment_has 242 '#229'
expect "TC-023 the hold of #242 removed after a held pass: the next pass launches #242 and names #228 and #229" "$p"

f1 priority:could factory-hold
MAX=1 pass
p=""
add exit_ok
add launched_is 230
expect "TC-024 a held awaited #242 takes no place: #230 is launched under the ordinary order" "$p"

echo "the order of the free places"
# Base bug #40 of AI request #90.
base_bug() { more "$(iss 90 type:ai-request,priority:must)"; more "$(iss 40 base-bug,type:technical)"; more_subs '{"90": [40]}'; }
f1
base_bug
MAX=1 pass
p=""
add exit_ok
add launched_is 40
expect "TC-025 base bug #40 and awaited #242 ready, one place: #40 is launched, #242 is not" "$p"

# F1, base bug #40, #20 whose wait for closed #10 has ended, #25 due an update retry.
fx_026() {
  f1
  base_bug
  more "$(iss 20 "$WAITING")"
  more "$(iss 25 type:use-case,factory:needs-human)"
  waits 20 10
  update_due 25
}
fx_026
MAX=5 pass
p=""
add exit_ok
add resumed_is 20
add launched_is '25 40 242 230'
add launch_lines_are '40 242 230'
expect "TC-026 an ended wait, an update retry, base bug #40, awaited #242 and #230, five places: #20, #25, #40, #242, #230 in that order" "$p"

f1 priority:should
MAX=1 pass
p=""
add exit_ok
add launched_is 242
add not_dispatched 230
expect "TC-027 one place, awaited #242 and #230 of the request in focus: #242 is launched, #230 is not" "$p"

# #20 waits for #50 of request #101 (should), #21 for #60 of request #102 (must).
fx_028() {
  new_fixture
  issues "$(iss 101 type:request,priority:should)" "$(iss 102 type:request,priority:must)" "$(iss 50 type:use-case)" "$(iss 60 type:use-case)" \
    "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")"
  subs '{"101": [50], "102": [60]}'
  waits 20 50
  waits 21 60
}
fx_028
MAX=1 pass
p=""
add exit_ok
add launched_is 60
add queue_has '#60 (must), #50 (should)'
expect "TC-028 awaited #50 (should) and #60 (must), one place: #60 is launched, #50 is next in the queue" "$p"

# #50 and #55 of the same should request, #55 first in its sub-issue list.
new_fixture
issues "$(iss 101 type:request,priority:should)" "$(iss 50 type:use-case)" "$(iss 55 type:use-case)" "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")"
subs '{"101": [55, 50]}'
waits 20 50
waits 21 55
MAX=1 pass
p=""
add exit_ok
add launched_is 50
expect "TC-029 awaited #50 and #55 of the same priority (#55 first in the request's list), one place: #50, the lowest number, is launched" "$p"

new_fixture
issues "$(iss 102 type:request,priority:must)" "$(iss 103 type:request,priority:could)" "$(iss 50 type:use-case)" "$(iss 60 type:use-case)" \
  "$(iss 70 type:use-case)" "$(iss 20 "$WAITING")" "$(iss 21 "$WAITING")" "$(iss 22 "$WAITING")"
subs '{"102": [70], "103": [50]}'
waits 20 50
waits 21 60
waits 22 70
MAX=3 pass
p=""
add exit_ok
add launched_is '70 50 60'
expect "TC-030 awaited #50 (could), #60 (no request), #70 (must), three places: launched #70, #50, #60" "$p"

f1 priority:could
base_bug
MAX=1 pass
p=""
add exit_ok
add queue_has 'order #40 (base bug), #242 (could), #230 (must)'
expect "TC-031 the queue line lists awaited #242 with its priority after base bug #40 and before #230" "$p"

f1 priority:could
more "$(iss 245 type:use-case)"
subs '{"140": [228, 229, 230], "281": [151, 245], "151": [242]}'
MAX=1 pass
p=""
add exit_ok
add no_line_with 242 'comes first'
add has_line 245 "request #140 comes first (this is #281's)"
add launched_is 242
expect "TC-032 #242 of request #281 is never held by #140 in focus; #245, an ordinary candidate of #281, still is" "$p"

echo "FACTORY_QUEUE_BY_REQUEST=off and FACTORY_MAX_ACTIVE=0"
p=""
f1 priority:could
MAX=1 BYREQ=off pass
add exit_ok
add launched_is 242
f1 priority:could
MAX=2 BYREQ=off pass
add exit_ok
add launched_is '242 230'
fx_026
MAX=5 BYREQ=off pass
add exit_ok
add resumed_is 20
add launched_is '25 40 242 230'
expect "TC-033 FACTORY_QUEUE_BY_REQUEST=off: #242 before #230 with one place, both with two, the full order of TC-026 holds" "$p"

p=""
f1 priority:could factory-hold
MAX=1 BYREQ=off pass
add exit_ok
add line_is "$HELD_LINE"
fx_028
MAX=1 BYREQ=off pass
add exit_ok
add launched_is 60
add queue_has '#60 (must), #50 (should)'
expect "TC-034 FACTORY_QUEUE_BY_REQUEST=off: the held line names #228, #229; #60 (must) goes before #50 (should)" "$p"

f1
more "$(iss 20 "$WAITING")"
waits 20 10
MAX=0 pass
p=""
add exit_ok
add launched_is ''
add resumed_is 20
expect "TC-035 F1 with FACTORY_MAX_ACTIVE=0: #242 is not launched, nothing new is launched, #20 whose wait ended still resumes" "$p"

echo "a launched awaited issue does not take the focus"
# #242 of request #281 (must) runs; #140 (should) has #228, #229 waiting and ready #230; #281 has ready #245.
fx_036() {
  new_fixture
  issues "$(iss 140 type:request,priority:should)" "$(iss 281 type:request,priority:must)" "$(iss 228 "$WAITING")" "$(iss 229 "$WAITING")" \
    "$(iss 151 type:use-case,factory:split)" "$(iss 242 type:use-case,factory:implement)" "$(iss 230 type:use-case)" "$(iss 245 type:use-case)"
  subs '{"140": [228, 229, 230], "281": [151, 245], "151": [242]}'
  waits 228 151
  waits 229 228
  running 242
}
fx_036
MAX=2 pass
p=""
add exit_ok
add launched_is 230
add has_line 245 "request #140 comes first (this is #281's)"
expect "TC-036 #242 runs as an awaited issue of #281 (must), #140 (should) has #228, #229 in the factory: #140 keeps the focus, #230 is launched" "$p"

fx_036
close_issue 228
close_issue 229
MAX=2 pass
p=""
add exit_ok
add launched_is 245
add has_line 230 "request #281 comes first (this is #140's)"
expect "TC-037 the same once #140 has no issue in the factory left: #242 counts for #281, which takes the focus" "$p"

fx_036
more "$(elsewhere 10)"
waits 228 10
MAX=2 pass
p=""
add exit_ok
add launched_is 245
add has_line 230 "request #281 comes first (this is #140's)"
expect "TC-038 #242 runs for #281 and no stopped issue waits for it: it counts for #281 as today, #245 is launched" "$p"

echo "an issue on the walk that cannot be read"
f1
touch "$FIX/subs-fail-151"
MAX=1 pass
p=""
add exit_ok
add launched_is 230
add has_line 242 'request #140 comes first'
add summary_has 'awaited: #151 not followed'
expect "TC-039 the sub-issues of #151 cannot be read: the pass exits 0, #242 is not awaited, #230 is launched, a line says #151 is not followed" "$p"

fx_005
touch "$FIX/fail-10"
MAX=1 pass
p=""
add exit_ok
add launched_is 5
add not_dispatched 9
expect "TC-040 #10 on the walk of TC-005 cannot be read: #9 is not awaited (#5 goes first) and the pass goes on" "$p"

f1
touch "$FIX/subs-fail-151"
waits 229 242
MAX=1 pass
p=""
add exit_ok
add launched_is 242
expect "TC-041 the sub-issues of #151 cannot be read but #229 waits for #242 directly: #242 is awaited and launched" "$p"

echo "--dry-run"
# The summary without its first line (time, dry-run mark, probe), the launch lines and the lines of requests waiting.
compared() { tail -n +2 "$1" | grep -vE "^#[0-9]+${TAB}launch${TAB}| waits for the owner "; }
f1
MAX=1 pass --dry-run
p=""
add exit_ok
add queue_has '#242 (could), #230 (must)'
add no_writes
add launched_is ''
cp "$FIX/out" "$FIX/out.dry"
MAX=1 pass
add exit_ok
[ "$(compared "$FIX/out.dry")" = "$(compared "$FIX/out")" ] ||
  p+="the dry run printed:"$'\n'"$(compared "$FIX/out.dry")"$'\n'"the real pass printed:"$'\n'"$(compared "$FIX/out")"$'\n'
expect "TC-042 --dry-run on F1: #242 before #230 in the queue line, the same lines as the real pass, nothing written or launched" "$p"

f1 priority:could factory-hold
MAX=1 pass --dry-run
p=""
add exit_ok
add line_is "$HELD_LINE"
add no_writes
expect "TC-043 --dry-run on F1 with #242 held: \"label factory-hold; #228, #229 wait for it\", nothing written" "$p"

echo "a launched awaited issue holds a place, and its waiters resume once it closes"
f1
MAX=1 pass
p=""
add exit_ok
add launched_is 242
running 242
MAX=1 pass
add exit_ok
add launched_is ''
add queue_has 'queue: 1 of 1 in development'
expect "TC-048 the pass after #242's launch, while it runs: #242 is not launched again and holds the place (1 of 1)" "$p"

# #228 and #229 both wait for #242 directly.
f1
waits 228 242
waits 229 242
MAX=1 pass
p=""
add exit_ok
add launched_is 242
close_issue 242
echo '[]' >"$FIX/runs.json"
MAX=2 pass
add exit_ok
add resumed_is '228 229'
expect "TC-049 once awaited #242 is merged and closed, #228 and #229 that waited for it resume" "$p"

echo "documentation"
section=$(awk '/^## Supervisor and repair/ {on = 1; next} on && /^## / {exit} on' core/docs/WORKFLOW.md)
p=""
[ -n "$section" ] || p+="core/docs/WORKFLOW.md has no section ## Supervisor and repair"$'\n'
grep -qiE 'wait has ended.*update retries.*base bugs.*awaited.*rest of the queue' <<<"$section" ||
  p+="no paragraph gives the order: wait has ended, update retries, base bugs, awaited, rest of the queue"$'\n'
grep -qiE 'chain' <<<"$section" || p+="the section does not mention chains"$'\n'
grep -iE 'split' <<<"$section" | grep -qiE 'sub-issue' || p+="the section does not say a split issue is followed to its sub-issues"$'\n'
grep -iE 'awaited' <<<"$section" | grep -qiE 'depend' || p+="the section does not say the dependencies of an awaited issue are followed"$'\n'
grep -iE 'awaited' <<<"$section" | grep -F 'factory-hold' | grep -qiE 'priority' ||
  p+="no paragraph says factory-hold and the priority still hold an awaited issue back"$'\n'
expect "TC-044 WORKFLOW.md, Supervisor and repair: the order of the places, chains, split issues, dependencies, what holds an awaited issue back" "$p"

giving=$(awk '/^## Giving it work/ {on = 1; next} on && /^## / {exit} on' docs/OPERATING.md)
p=""
grep -iE 'wait(s|ing)? for' <<<"$giving" | grep -iE 'ahead|first' | grep -iE 'another request' | grep -iE 'lower priority' |
  grep -qF 'factory-hold' ||
  p+="no paragraph of Giving it work says an issue that stopped issues wait for goes ahead, also of another request or a lower priority, except with factory-hold"$'\n'
expect "TC-045 OPERATING.md, Giving it work: an issue stopped issues wait for goes ahead, also of another request or lower priority, except factory-hold" "$p"

header=$(awk '!/^(\/\/|#!)/ {exit} {sub(/^\/\/ ?/, ""); print}' core/bin/supervisor.mjs | tr '\n' ' ' | tr -s ' ')
p=""
grep -qiE 'base bugs?[^.]*awaited[^.]*rest of the queue' <<<"$header" ||
  p+="the header comment does not give the order base bugs, awaited issues, the rest of the queue in one sentence"$'\n'
expect "TC-046 the header comment of supervisor.mjs puts awaited issues after base bugs and before the rest of the queue" "$p"

# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE="The supervisor launches first the issue that stopped issues wait for, following chains and the sub-issues of a split issue, also when it belongs to a request that is not in focus."
p=""
frags=()
for f in changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$SENTENCE" "$f" && frags+=("$f")
done
[ "${#frags[@]}" -gt 0 ] || grep -qF -- "$SENTENCE" CHANGELOG.md || p+="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"$'\n'
for f in "${frags[@]}"; do o=$(tools/release.sh check "$f") || p+="$o"$'\n'; done
expect "TC-047 the changelog says the supervisor launches first the issue stopped issues wait for, in a well-formed fragment" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
