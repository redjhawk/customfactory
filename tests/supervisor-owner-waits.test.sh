#!/usr/bin/env bash
# The focus moves on when a wait cannot end without the owner (#276): core/bin/supervisor.mjs run as a process, one
# pass per run, against a fake gh that answers from a fixture (open issues, runs, sub-issues, the comments of each
# issue) and logs every call, and a fake claude (probe and ranking agent). Then the documentation checks. Offline: no
# GitHub, no Claude.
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
# gives them). A comment posted on #n is kept in posted/<time>-<n>. A file fail-<n> makes every read of #n fail (its
# state, its sub-issues, its dependencies) as GitHub does when it errs; subs-fail-<n> makes only the read of #n's
# sub-issues fail. Every call is logged, one line, to $FAKE_FIX/calls.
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
    body=$(cat)
    mkdir -p "$fix/posted"
    printf '%s\n' "$body" >"$fix/posted/$(date +%s%N)-$3"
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
# The fake claude: the ranking agent fails (the queue goes by order and age); the probe prints the nonce it reads, as on
# a working runner.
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
issues() { printf '%s\n' "$@" | jq -s . >"$FIX/open.json"; }
more() { jq --argjson i "$1" '. + [$i]' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"; } # more <issue JSON>
subs() { printf '%s\n' "$1" >"$FIX/subs.json"; }
set_labels() { # set_labels <n> <labels, comma-separated>: the labels of open #n become these
  jq --argjson n "$1" --arg l "$2" 'map(if .number == $n then .labels = ($l | split(",") | map(select(length > 0)) | map({name: .})) else . end)' \
    "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"
}
runs_of() { # runs_of <status> <issue>...: a factory run of each with this status (the only runs)
  local status=$1
  shift
  printf '%s\n' "$@" | jq -s --arg s "$status" 'to_entries | map({databaseId: (.key + 1), displayTitle: "factory #\(.value)", status: $s,
    conclusion: null, createdAt: "2026-11-01T00:00:00Z", updatedAt: "2026-11-01T00:00:00Z"})' >"$FIX/runs.json"
}
running() { runs_of in_progress "$@"; } # running <issue>...: a factory run of each is in progress
comment() { # comment <created at> <body lines>...: one comment of the owner's token, as JSON
  jq -nc --arg at "$1" --arg b "$(printf '%s\n' "${@:2}")" '{user: {login: "owner"}, body: $b, created_at: $at}'
}
comments() { local n=$1; shift; printf '%s\n' "$@" | jq -s . >"$FIX/comments-$n.json"; } # comments <n> <comment JSON>...
stop_c() { # stop_c <at> <marker JSON>: the stop comment of a factory run
  comment "$1" '<!-- agent-factory -->' "<!-- factory-stop $2 -->" 'The run stopped.'
}
wait_stop() { stop_c 2026-11-01T00:00:00Z "{\"reason\":\"waiting-issue\",\"stage\":\"implement\",\"round\":1,\"waiting_on\":$1}"; }
waits() { comments "$1" "$(wait_stop "$2")"; } # waits <issue> <waited for>: the issue's last stop waits for that issue
asks() { comments "$1" "$(stop_c 2026-11-01T00:00:00Z '{"reason":"questions","stage":"spec","round":0}')"; } # asks <n>: stopped for the owner
WAITING=type:use-case,factory:waiting
ASKING=type:use-case,factory:needs-input
# A split issue: factory:tickets (the owner's label: it waits to be split, never launched, not in the factory).
SPLIT=type:use-case,factory:tickets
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
# The issues dispatched in the last pass, in the order of the calls.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$FIX/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
# The issues resumed in the last pass: a relaunch comment of the supervisor posted on them, ascending.
resumed() {
  local f
  for f in "$FIX"/posted/*; do [ -f "$f" ] && grep -qF '"action":"relaunch"' "$f" && echo "${f##*-}"; done | sort -n | tr '\n' ' ' | sed 's/ $//'
}
summary() { printf 'the summary:\n%s\n' "$(cat "$FIX/out")"; }
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
launched_is() { [ "$(launched)" = "$1" ] || { echo "dispatched '$(launched)', expected '$1'"; summary; }; }
resumed_is() { [ "$(resumed)" = "$1" ] || { echo "resumed '$(resumed)', expected '$1'"; summary; }; }
not_dispatched() { [[ " $(launched) " != *" $1 "* ]] || echo "#$1 was dispatched"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on() { # writes_on <number>...: the write calls that name one of these issues
  local re
  re=$(IFS='|'; echo "$*")
  writes | grep -wE "$re" | sed 's/^/write call: /'
}
nothing_stopped() { ! grep -qE '^run cancel( |$)' "$FIX/calls" || printf 'a run was cancelled:\n%s\n' "$(grep -E '^run cancel' "$FIX/calls")"; }
has_line() { # has_line <n> <text>: a summary line of #n contains the text
  grep -E "^#$1${TAB}" "$FIX/out" | grep -qF -- "$2" || { printf 'no summary line of #%s with "%s"; ' "$1" "$2"; summary; }
}
line_is() { grep -qxF -- "$1" "$FIX/out" || { printf 'no summary line "%s"; ' "$1"; summary; }; } # one whole line of the summary
no_owner_wait() { # no "waits for the owner" line
  ! grep -qF 'waits for the owner' "$FIX/out" || printf 'the summary has a "waits for the owner" line: %s\n' "$(grep -F 'waits for the owner' "$FIX/out")"
}
# The cause lines of the summary (`#W waits for #H: ...`, `#A, #B wait for each other`, `#A waits for itself`, `#W waits
# for #A, #B, which wait for each other`), in their order, joined by `|`.
causes() { grep -E '^#[0-9]+(, #[0-9]+)* waits? for (#[0-9]+|itself|each other)' "$FIX/out" | tr '\n' '|' | sed 's/|$//'; }
causes_are() { [ "$(causes)" = "$1" ] || { printf "cause lines '%s', expected '%s'; " "$(causes)" "$1"; summary; }; }
no_causes() { causes_are ''; }

# Fixture F1: request #140 (must) owns only #228, stopped waiting for #242. #242 is never launched, open, in request #281
# (could by default) and carries factory-hold by default. Request #150 (should) owns ready use case #155.
# f1 [priority labels of #281, comma-separated; "" for none] [more labels of #242; "" for none] [author of #242] [body of #242]
f1() {
  local prio=${1-priority:could} lab=${2-factory-hold} author=${3:-owner} body=${4:-}
  new_fixture
  issues "$(iss 140 type:request,priority:must)" "$(iss 150 type:request,priority:should)" "$(iss 281 "type:request${prio:+,$prio}")" \
    "$(iss 228 "$WAITING")" "$(iss 242 "type:use-case${lab:+,$lab}" "$author" "$body")" "$(iss 155 type:use-case)"
  subs '{"140": [228], "150": [155], "281": [242]}'
  waits 228 242
}
# A circular wait: request #140 (must) owns only #12 and #15, stopped waiting for each other; request #150 (should)
# owns ready #155.
cycle() {
  new_fixture
  issues "$(iss 140 type:request,priority:must)" "$(iss 150 type:request,priority:should)" "$(iss 12 "$WAITING")" "$(iss 15 "$WAITING")" \
    "$(iss 155 type:use-case)"
  subs '{"140": [12, 15], "150": [155]}'
  waits 12 15
  waits 15 12
}
HELD='#228 waits for #242: label factory-hold'
CYCLE='#12, #15 wait for each other'
# The `waits for the owner` line lists the issues highest number first (FR-FOCUSWAIT-005, kept by FR-OWNERWAIT-005).
F1_WAITS='request #140 waits for the owner (#228); next: request #150'
CYCLE_WAITS='request #140 waits for the owner (#15, #12); next: request #150'

echo "a wait for a held issue passes the focus on"
f1
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add not_dispatched 242
add causes_are "$HELD"
add line_is "$F1_WAITS"
expect "TC-001 F1, one place: #155 is launched, #242 is not, the summary names \"$HELD\" and \"$F1_WAITS\"" "$p"

f1 "" ""
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#228 waits for #242: no priority'
expect "TC-002 #242 not held but its request #281 has no priority: #155 is launched, \"#228 waits for #242: no priority\"" "$p"

f1 priority:wont ""
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "#228 waits for #242: priority won't"
expect "TC-003 #281 is priority:wont: #155 is launched, \"#228 waits for #242: priority won't\"" "$p"

f1 priority:must,priority:could ""
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#228 waits for #242: conflicting priority labels'
expect "TC-004 #281 has two priority labels: #155 is launched, \"#228 waits for #242: conflicting priority labels\"" "$p"

f1 priority:could question
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#228 waits for #242: label question'
expect "TC-005 #242 carries the excluding label question instead of factory-hold: #155 is launched, \"#228 waits for #242: label question\"" "$p"

f1 priority:could "" stranger
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#228 waits for #242: author not trusted'
expect "TC-006 #242's author is not trusted, no label: #155 is launched, \"#228 waits for #242: author not trusted\"" "$p"

echo "the walk follows split issues, dependencies and chains"
# #228 waits for split #151 of request #281, whose sub-issues are held #242 (open) and #244 (closed).
f1
more "$(iss 151 "$SPLIT")"
waits 228 151
subs '{"140": [228], "150": [155], "281": [151], "151": [242, 244]}'
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$HELD"
expect "TC-007 #228 waits for split #151 whose only open sub-issue is held #242: #155 is launched, only \"$HELD\", nothing on #151 or #244" "$p"

f1 priority:could "" owner $'## Blocked by\n\n- #9'
more "$(iss 9 type:use-case,factory-hold)"
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#228 waits for #9: label factory-hold'
expect "TC-008 #228 waits for #242, never launched and blocked by held #9: #155 is launched, \"#228 waits for #9: label factory-hold\"" "$p"

# #228 waits for #243, stopped in the factory waiting for held #242; both are #140's.
f1
more "$(iss 243 "$WAITING")"
subs '{"140": [228, 243], "150": [155], "281": [242]}'
waits 228 243
waits 243 242
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$HELD|#243 waits for #242: label factory-hold"
expect "TC-009 #228 waits for #243, which waits for held #242: #155 is launched, one line for #228 then one for #243" "$p"

# #228 waits for split #151 whose open sub-issues #243 and #242 are both held.
f1
more "$(iss 151 "$SPLIT")"
more "$(iss 243 type:use-case,factory-hold)"
subs '{"140": [228], "150": [155], "281": [151], "151": [243, 242]}'
waits 228 151
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$HELD|#228 waits for #243: label factory-hold"
expect "TC-010 #228 reaches held #242 and held #243: one line each, #242 first, #155 is launched" "$p"

f1
more "$(iss 229 "$WAITING")"
more "$(iss 243 type:use-case,factory-hold)"
subs '{"140": [228, 229], "150": [155], "281": [242, 243]}'
waits 229 243
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$HELD|#229 waits for #243: label factory-hold"
add line_is 'request #140 waits for the owner (#229, #228); next: request #150'
expect "TC-011 #228 and #229 of #140 wait for held issues: both cause lines, #228 first, and \"request #140 waits for the owner (#229, #228)\"" "$p"

echo "a circular wait passes the focus on"
cycle
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$CYCLE"
add line_is "$CYCLE_WAITS"
expect "TC-012 #12 and #15 wait for each other: #155 is launched, \"$CYCLE\" once and \"$CYCLE_WAITS\"" "$p"

cycle
jq 'reverse' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"
subs '{"140": [15, 12], "150": [155]}'
MAX=1 pass
p=""
add exit_ok
add causes_are "$CYCLE"
expect "TC-013 the same with #15 listed before #12: the line is still \"$CYCLE\"" "$p"

new_fixture
issues "$(iss 140 type:request,priority:must)" "$(iss 150 type:request,priority:should)" "$(iss 12 "$WAITING")" "$(iss 15 "$WAITING")" \
  "$(iss 18 "$WAITING")" "$(iss 155 type:use-case)"
subs '{"140": [12, 15, 18], "150": [155]}'
waits 12 15
waits 15 18
waits 18 12
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#12, #15, #18 wait for each other'
expect "TC-014 #12 → #15 → #18 → #12: \"#12, #15, #18 wait for each other\", the focus passes to #150" "$p"

new_fixture
issues "$(iss 140 type:request,priority:must)" "$(iss 150 type:request,priority:should)" "$(iss 12 "$WAITING")" "$(iss 155 type:use-case)"
subs '{"140": [12], "150": [155]}'
waits 12 12
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are '#12 waits for itself'
expect "TC-015 #12 waits for itself, the only issue of #140: \"#12 waits for itself\", #155 is launched" "$p"

cycle
more "$(iss 20 "$WAITING")"
subs '{"140": [12, 15, 20], "150": [155]}'
waits 20 12
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$CYCLE|#20 waits for #12, #15, which wait for each other"
expect "TC-016 #20 waits for #12 of the cycle #12, #15: \"$CYCLE\" and \"#20 waits for #12, #15, which wait for each other\", the focus passes on" "$p"

# #12 waits for split #151 of #140, whose only open sub-issue is #15; #15 waits for #12.
cycle
more "$(iss 151 "$SPLIT")"
subs '{"140": [12, 151], "150": [155], "151": [15]}'
waits 12 151
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add causes_are "$CYCLE"
expect "TC-017 a cycle through split #151: \"$CYCLE\", the split issue is not named, the focus passes on" "$p"

echo "a wait that goes on keeps the focus"
# keeps_focus: #140 keeps the focus (#155 is held by it), no cause line, no "waits for the owner" line.
keeps_focus() { add exit_ok; add not_dispatched 155; add has_line 155 'request #140 comes first'; add no_causes; add no_owner_wait; }
f1 priority:could factory:implement
running 242
MAX=2 pass
p=""
keeps_focus
expect "TC-018 #228 waits for #242, which is running: #140 keeps the focus, no cause line" "$p"

f1 priority:could factory:spec
runs_of queued 242
MAX=2 pass
p=""
keeps_focus
expect "TC-019 #228 waits for #242, queued in the factory: #140 keeps the focus, no cause line" "$p"

# #242 stopped with an error long ago: the factory relaunches it on its own.
f1 priority:could factory:implement
comments 242 "$(stop_c 2026-11-01T00:00:00Z '{"reason":"error","stage":"implement","round":1}')"
MAX=2 pass
p=""
add resumed_is 242
keeps_focus
expect "TC-020 #228 waits for #242, which the factory relaunches on its own: #140 keeps the focus, no cause line" "$p"

f1 priority:could ""
MAX=2 pass
p=""
add launched_is 242
keeps_focus
f1 priority:could ""
more "$(iss 300 type:use-case,factory:implement)"
running 300
MAX=1 pass
add exit_ok
add launched_is ''
add no_causes
add no_owner_wait
expect "TC-021 #228 waits for #242, never launched, not held, no dependency: #140 keeps the focus, with or without a free place" "$p"

f1
more "$(iss 151 "$SPLIT")"
more "$(iss 243 type:use-case)"
subs '{"140": [228], "150": [155], "281": [151], "151": [242, 243]}'
waits 228 151
MAX=2 pass
p=""
add launched_is 243
keeps_focus
expect "TC-022 #228 waits for split #151 with held #242 and launchable #243: #140 keeps the focus, no cause line" "$p"

f1 priority:could "" owner $'## Blocked by\n\n- #9\n- #10'
more "$(iss 9 type:use-case,factory-hold)"
more "$(iss 10 type:use-case,factory:implement)"
running 10
MAX=2 pass
p=""
keeps_focus
expect "TC-023 #228 waits for #242 blocked by held #9 and by running #10: #140 keeps the focus, no cause line" "$p"

# #12 waits for #15, #15 for split #151 of #140, whose open sub-issues are #12 and #30 (never launched, not held).
cycle
more "$(iss 151 "$SPLIT")"
more "$(iss 30 type:use-case)"
subs '{"140": [151, 15], "150": [155], "151": [12, 30]}'
waits 15 151
MAX=2 pass
p=""
add launched_is 30
keeps_focus
expect "TC-024 #12 and #15 wait for each other through #151, which also leads to launchable #30: #140 keeps the focus, no cycle line" "$p"

f1
more "$(iss 230 type:use-case)"
subs '{"140": [228, 230], "150": [155], "281": [242]}'
MAX=1 pass
p=""
add exit_ok
add launched_is 230
add not_dispatched 155
add no_owner_wait
add causes_are "$HELD"
expect "TC-025 #140 has #228 waiting for held #242 and ready #230, one place: #230 is launched, not #155, the cause line is still written" "$p"

f1
more "$(iss 300 type:use-case,factory:implement)"
subs '{"140": [228, 300], "150": [155], "281": [242]}'
running 300
MAX=2 pass
p=""
add exit_ok
add not_dispatched 155
add has_line 155 'request #140 comes first'
add no_owner_wait
add causes_are "$HELD"
expect "TC-026 #140 has #228 waiting for held #242 and running #300: #140 keeps the focus, the cause line of #228 is written" "$p"

f1
more "$(iss 229 "$ASKING")"
subs '{"140": [228, 229], "150": [155], "281": [242]}'
asks 229
MAX=1 pass
p=""
add exit_ok
add launched_is 155
add line_is 'request #140 waits for the owner (#229, #228); next: request #150'
expect "TC-027 #228 waits for held #242, #229 asks the owner questions: the focus passes to #150, \"request #140 waits for the owner (#229, #228)\"" "$p"

echo "an issue on the walk that cannot be read"
# #228 waits for split #151 of #281, whose sub-issues cannot be read; #5 is a ready loose issue.
f1
more "$(iss 151 "$SPLIT")"
more "$(iss 5 type:use-case)"
subs '{"140": [228], "150": [155], "281": [151], "151": [242]}'
waits 228 151
touch "$FIX/subs-fail-151"
MAX=1 pass
p=""
add launched_is 5
keeps_focus
expect "TC-028 the sub-issues of #151 cannot be read: #140 keeps the focus, no cause line, the pass launches loose #5" "$p"

f1
touch "$FIX/fail-242"
MAX=1 pass
p=""
keeps_focus
expect "TC-029 the state of held #242 cannot be read: #140 keeps the focus, no cause line, the pass finishes" "$p"

# #242 is blocked by #9, beyond the open issues, whose state cannot be read.
f1 priority:could "" owner $'## Blocked by\n\n- #9'
touch "$FIX/fail-9"
MAX=1 pass
p=""
keeps_focus
expect "TC-030 the dependency of #242 cannot be read: #140 keeps the focus, no cause line for #228" "$p"

f1
more "$(iss 151 "$SPLIT")"
more "$(iss 243 type:use-case,factory-hold)"
subs '{"140": [228], "150": [155], "281": [151], "151": [242, 243]}'
waits 228 151
touch "$FIX/fail-243"
MAX=1 pass
p=""
keeps_focus
expect "TC-031 #228 reaches held #242 and #243, whose state cannot be read: #140 keeps the focus, no cause line" "$p"

f1
more "$(iss 229 "$WAITING")"
more "$(iss 243 type:use-case,factory-hold)"
subs '{"140": [228, 229], "150": [155], "281": [242, 243]}'
waits 229 243
touch "$FIX/fail-243"
MAX=1 pass
p=""
add exit_ok
add causes_are "$HELD"
add has_line 155 'request #140 comes first'
expect "TC-032 #228 reaches held #242, #229 an unreadable #243: \"$HELD\" only, the pass goes on" "$p"

echo "the owner removes the cause"
f1
MAX=1 pass
p=""
add causes_are "$HELD"
set_labels 242 type:use-case
MAX=1 pass
add exit_ok
add launched_is 242
add no_causes
add no_owner_wait
expect "TC-033 factory-hold removed from #242 after a held pass: the next pass launches #242, no cause line, no \"waits for the owner\" line" "$p"

f1 "" ""
MAX=1 pass
p=""
add causes_are '#228 waits for #242: no priority'
set_labels 281 type:request,priority:should
MAX=1 pass
add exit_ok
add launched_is 242
add no_causes
expect "TC-034 #281 given priority:should after a pass with no priority: the next pass launches #242, the cause line is gone" "$p"

cycle
MAX=2 pass
p=""
add causes_are "$CYCLE"
comments 15 "$(wait_stop 12)" "$(comment 2026-11-01T02:00:00Z 'Go on, please.')"
MAX=2 pass
add exit_ok
add no_causes
add no_owner_wait
add has_line 155 'request #140 comes first'
expect "TC-035 the owner answers #15, which no longer waits for #12: no cycle line, #140 takes the focus by today's rules" "$p"

# #140 (should) has only #228 waiting for held #242; #150 (must) has running #160 and ready #155. Then the hold is
# removed and #140 gets ready #230: both requests have work, and the priority decides as today.
f1
set_labels 140 type:request,priority:should
set_labels 150 type:request,priority:must
more "$(iss 160 type:use-case,factory:implement)"
subs '{"140": [228], "150": [155, 160], "281": [242]}'
running 160
MAX=3 pass
p=""
add launched_is 155
set_labels 242 type:use-case
more "$(iss 230 type:use-case)"
subs '{"140": [228, 230], "150": [155, 160], "281": [242]}'
MAX=3 pass
add exit_ok
add launched_is '242 155'
add has_line 230 'request #150 comes first'
expect "TC-036 once #140's cause is removed, the focus goes by today's rules to #150 (must): #140 gets no precedence for having waited" "$p"

echo "FACTORY_QUEUE_BY_REQUEST=off"
f1
MAX=1 BYREQ=off pass
p=""
add exit_ok
add causes_are "$HELD"
add no_owner_wait
add launched_is 155
expect "TC-037 F1 with FACTORY_QUEUE_BY_REQUEST=off: \"$HELD\" is written, no \"waits for the owner\" line, #155 is launched" "$p"

cycle
MAX=1 BYREQ=off pass
p=""
add exit_ok
add causes_are "$CYCLE"
add no_owner_wait
expect "TC-038 the circular wait with FACTORY_QUEUE_BY_REQUEST=off: \"$CYCLE\" is written, no \"waits for the owner\" line" "$p"

echo "--dry-run, and nothing written or stopped"
# The cause lines and the "waits for the owner" lines of the last pass.
owner_lines() { { causes | tr '|' '\n'; grep -F 'waits for the owner' "$FIX/out"; } | sed '/^$/d'; }
p=""
for fx in f1 cycle; do
  "$fx"
  MAX=1 pass --dry-run
  add exit_ok
  add no_writes
  dry=$(owner_lines)
  MAX=1 pass
  [ -n "$dry" ] && [ "$dry" = "$(owner_lines)" ] ||
    p+="$fx: the dry run printed:"$'\n'"$dry"$'\n'"the real pass printed:"$'\n'"$(owner_lines)"$'\n'
done
expect "TC-039 --dry-run on F1 and on the circular wait: the same cause and \"waits for the owner\" lines as a real pass, nothing written" "$p"

p=""
f1
MAX=1 pass
add exit_ok
add writes_on 228 242
add nothing_stopped
cycle
MAX=1 pass
add exit_ok
add writes_on 12 15
add nothing_stopped
expect "TC-040 real passes on F1 and on the circular wait: no comment, label or edit on #228, #242, #12 or #15, no run cancelled" "$p"

f1
MAX=1 pass
first=$(causes)
MAX=1 pass
p=""
add exit_ok
[ "$first" = "$HELD" ] && [ "$(causes)" = "$HELD" ] || p+="cause lines of the two passes: '$first' then '$(causes)', expected '$HELD' each"$'\n'
expect "TC-041 F1 run twice: each summary has \"$HELD\" once" "$p"

echo "documentation"
section=$(awk '/^\*\*One request at a time\.\*\*/ {on = 1; print; next} on && /^(\*\*|## )/ {exit} on' core/docs/WORKFLOW.md)
header=$(awk '!/^(\/\/|#!)/ {exit} {sub(/^\/\/ ?/, ""); print}' core/bin/supervisor.mjs | tr '\n' ' ' | tr -s ' ')
p=""
[ -n "$section" ] || p+="core/docs/WORKFLOW.md has no paragraph **One request at a time.**"$'\n'
grep -qiE 'held issue' <<<"$section" || p+="the section does not say a wait for a held issue counts as waiting for the owner"$'\n'
grep -qiE 'circular|each other' <<<"$section" || p+="the section does not say a circular wait counts as waiting for the owner"$'\n'
grep -qF -- "$HELD" <<<"$section" || p+="the section does not show the line: $HELD"$'\n'
grep -qF -- "$CYCLE" <<<"$section" || p+="the section does not show the line: $CYCLE"$'\n'
grep -qiE 'held issue' <<<"$header" || p+="the header comment of supervisor.mjs does not mention a wait for a held issue"$'\n'
grep -qiE 'circular|each other' <<<"$header" || p+="the header comment of supervisor.mjs does not mention a circular wait"$'\n'
expect "TC-042 WORKFLOW.md, One request at a time, and the supervisor's header: held issues and circular waits count as waiting for the owner" "$p"

p=""
grep -iE '\bheld\b' docs/OPERATING.md | grep -iE 'remove' | grep -iE 'priority' | grep -qiE 'drop|close' ||
  p+="no paragraph of OPERATING.md says to release a held issue (remove the label, give its request a priority) or drop the waiting issue"$'\n'
grep -iE 'circular|each other' docs/OPERATING.md | grep -qiE 'remove' ||
  p+="no paragraph of OPERATING.md says to remove the wait on one of the issues of a circular wait"$'\n'
expect "TC-043 OPERATING.md says what the owner does for a held issue and for a circular wait" "$p"

entry=$(grep -E '^- \*\*Issue that waits for a person\*\*' docs/GLOSSARY.md)
p=""
grep -qiE '\bheld\b' <<<"$entry" || p+="the glossary entry does not include a wait that reaches only held issues: $entry"$'\n'
grep -qiE 'circular|each other' <<<"$entry" || p+="the glossary entry does not include a circular wait: $entry"$'\n'
expect "TC-044 GLOSSARY.md, Issue that waits for a person, includes the waits for held issues and the circular waits" "$p"

# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE="The queue no longer stands still when the request in focus only waits for an issue you hold back, or for issues that wait for each other: the focus passes to the next request and the summary names the cause."
p=""
frags=()
for f in changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$SENTENCE" "$f" && frags+=("$f")
done
[ "${#frags[@]}" -gt 0 ] || grep -qF -- "$SENTENCE" CHANGELOG.md || p+="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"$'\n'
for f in "${frags[@]}"; do o=$(tools/release.sh check "$f") || p+="$o"$'\n'; done
expect "TC-045 the changelog says the queue no longer stands still on a held issue or a circular wait, in a well-formed fragment" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
