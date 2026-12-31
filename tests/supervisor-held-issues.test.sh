#!/usr/bin/env bash
# The issues not launched are listed when no place is free (#277): core/bin/supervisor.mjs run as a process, one pass
# per run, against a fake gh that answers from a fixture and logs every call, and a fake claude (probe and ranking
# agent) that logs every call. Offline: no GitHub, no Claude. Issue numbers are illustrative.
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
# parent), comments-<n>.json (the comments of #n, as the REST API gives them). A file fail-<n> makes every read of #n
# fail; subs-fail-<n> makes only the read of #n's sub-issues fail. Every call is logged, one line, to $FAKE_FIX/calls.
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
  "issue comment") cat >/dev/null; exit 0 ;;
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
# The fake claude logs each call to $FAKE_FIX/claude ("rank" or "probe"). The ranking agent prints $FAKE_FIX/rank.json
# when it exists and fails otherwise (the queue goes by age); the probe prints the nonce it reads, as on a working runner.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  if [ "$a" = --json-schema ]; then
    cat >/dev/null
    echo rank >>"$FAKE_FIX/claude"
    if [ -f "$FAKE_FIX/rank.json" ]; then cat "$FAKE_FIX/rank.json"; exit 0; fi
    echo 'ranking agent down' >&2
    exit 1
  fi
done
echo probe >>"$FAKE_FIX/claude"
cat .factory-probe
EOF
chmod +x "$BIN/gh" "$BIN/claude"

FIX=""
new_fixture() {
  FIX=$(mktemp -d "$TMP/fix.XXXXXX")
  mkdir "$FIX/work"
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
running() { # running <issue>...: a factory run of each is in progress (the only runs)
  printf '%s\n' "$@" | jq -s 'to_entries | map({databaseId: (.key + 1), displayTitle: "factory #\(.value)", status: "in_progress",
    conclusion: null, createdAt: "2026-11-01T00:00:00Z", updatedAt: "2026-11-01T00:00:00Z"})' >"$FIX/runs.json"
}
comment() { # comment <created at> <body lines>...: one comment of the owner's token, as JSON
  jq -nc --arg at "$1" --arg b "$(printf '%s\n' "${@:2}")" '{user: {login: "owner"}, body: $b, created_at: $at}'
}
comments() { local n=$1; shift; printf '%s\n' "$@" | jq -s . >"$FIX/comments-$n.json"; } # comments <n> <comment JSON>...
stop_c() { comment "$1" '<!-- agent-factory -->' "<!-- factory-stop $2 -->" 'The run stopped.'; } # stop_c <at> <marker JSON>
waits() { # waits <issue> <waited for> [at]: the issue's last stop waits for that issue
  comments "$1" "$(stop_c "${3:-2026-11-01T00:00:00Z}" "{\"reason\":\"waiting-issue\",\"stage\":\"implement\",\"round\":1,\"waiting_on\":$2}")"
}
WAITING=type:use-case,factory:waiting
IMPLEMENT=type:use-case,factory:implement
# in_dev <n>...: issues in development, each with a run in progress; each takes a place.
in_dev() { local n; for n in "$@"; do more "$(iss "$n" "$IMPLEMENT")"; done; running "$@"; }
# limit_waits <n>: #n stopped on the usage limit, which resets in two hours; it takes a place.
limit_waits() {
  more "$(iss "$1" type:use-case,factory:waiting-limit)"
  comments "$1" "$(stop_c 2026-11-01T00:00:00Z "{\"reason\":\"usage-limit\",\"stage\":\"implement\",\"round\":1,\"resets_at\":\"$(date -u -d '+2 hours' +%Y-%m-%dT%H:%M:%SZ)\"}")"
}
# pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $FIX/out, exit code in $FIX/rc, the
# calls of claude in $FIX/claude.
pass() {
  : >"$FIX/calls"
  : >"$FIX/claude"
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL -u FACTORY_VERSION_FILE \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    node "$ROOT/core/bin/supervisor.mjs" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
summary() { printf 'the summary:\n%s\n' "$(cat "$FIX/out")"; }
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
writes() { grep -E '^(issue (comment|edit|close|create)|label create|workflow run)( |$)' "$FIX/calls"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on() { # writes_on <number>...: the write calls that name one of these issues
  local re
  re=$(IFS='|'; echo "$*")
  writes | grep -wE "$re" | sed 's/^/write call: /'
}
# The issues dispatched in the last pass, in the order of the calls.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$FIX/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
launched_is() { [ "$(launched)" = "$1" ] || { echo "dispatched '$(launched)', expected '$1'"; summary; }; }
line_is() { grep -qxF -- "$1" "$FIX/out" || { printf 'no summary line "%s"; ' "$1"; summary; }; } # one whole line of the summary
held_is() { line_is "#$1${TAB}not launched${TAB}$2"; } # held_is <n> <reason>: #n's not launched line, whole
queue_is() { # queue_is <line>: the queue line, whole
  [ "$(grep -E '^queue:' "$FIX/out")" = "$1" ] || printf 'the queue line is "%s", expected "%s"\n' "$(grep -E '^queue:' "$FIX/out")" "$1"
}
queue_has() { grep -E '^queue:' "$FIX/out" | grep -qF -- "$1" || printf 'the queue line does not show "%s": %s\n' "$1" "$(grep -E '^queue:' "$FIX/out")"; }
not_launched_lines() { grep -E "^#[0-9]+${TAB}not launched${TAB}" "$FIX/out"; }
# The issues of the not launched lines, in their order.
held_order() { not_launched_lines | cut -f1 | tr -d '#' | tr '\n' ' ' | sed 's/ $//'; }
held_order_is() { [ "$(held_order)" = "$1" ] || { echo "not launched lines of '$(held_order)', expected '$1'"; summary; }; }
one_held_line() { # one_held_line <n>...: each issue has exactly one not launched line
  local n c
  for n in "$@"; do
    c=$(not_launched_lines | grep -cE "^#$n${TAB}")
    [ "$c" = 1 ] || { printf '#%s has %s not launched lines; ' "$n" "$c"; summary; }
  done
}
no_held_line() { # no_held_line <n>...: none of these issues has a not launched line
  local n
  for n in "$@"; do ! not_launched_lines | grep -qE "^#$n${TAB}" || printf 'a not launched line of #%s: %s\n' "$n" "$(not_launched_lines | grep -E "^#$n${TAB}")"; done
}
nowhere() { ! grep -qF -- "$1" "$FIX/out" || printf 'the summary has "%s":\n%s\n' "$1" "$(grep -F -- "$1" "$FIX/out")"; }
not_reason() { # not_reason <text> <n>...: no not launched line of these issues has the text
  local n text=$1
  shift
  for n in "$@"; do ! not_launched_lines | grep -E "^#$n${TAB}" | grep -qF -- "$text" || printf '#%s has "%s"\n' "$n" "$text"; done
}
no_claude() { [ ! -s "$FIX/claude" ] || printf 'claude was called: %s\n' "$(tr '\n' ' ' <"$FIX/claude")"; }
ranked_once() { [ "$(grep -cx rank "$FIX/claude")" = 1 ] || printf 'ranking calls: %s, expected 1\n' "$(grep -cx rank "$FIX/claude")"; }
# The lines compared between two passes: the queue line and the not launched lines.
compared() { grep -E "^queue:|^#[0-9]+${TAB}not launched${TAB}" "$1"; }
same_lines() { # same_lines <file of the other pass>: the queue and not launched lines equal those of the last pass
  [ "$(compared "$1")" = "$(compared "$FIX/out")" ] ||
    printf 'the other pass printed:\n%s\nthis pass printed:\n%s\n' "$(compared "$1")" "$(compared "$FIX/out")"
}

# Fixture F1: two issues in development (#1, #2), #242 ready and awaited by stopped #228 and #229 (#229 stopped first).
f1() {
  new_fixture
  issues "$(iss 242 type:use-case)" "$(iss 229 "$WAITING")" "$(iss 228 "$WAITING")"
  in_dev 1 2
  waits 229 242 2026-11-01T00:00:00Z
  waits 228 242 2026-11-01T01:00:00Z
}
F1_LINE="#242${TAB}not launched${TAB}no free place; #228, #229 wait for it"

echo "no free place"
f1
MAX=2 pass
p=""
add exit_ok
add queue_is 'queue: 2 of 2 in development'
add line_is "$F1_LINE"
add one_held_line 242
add launched_is ''
expect "TC-001 MAX=2, two running, #242 ready and awaited by #228 and #229: queue 2 of 2 with no order, one line \"no free place; #228, #229 wait for it\"" "$p"

# Request #140 (must) has #30, #141 (no priority) has #31, #142 (should) has #32; #1 runs, loose.
new_fixture
issues "$(iss 140 type:request,priority:must)" "$(iss 141 type:request)" "$(iss 142 type:request,priority:should)" \
  "$(iss 32 type:use-case)" "$(iss 31 type:use-case)" "$(iss 30 type:use-case)"
subs '{"140": [30], "141": [31], "142": [32]}'
in_dev 1
MAX=1 pass
p=""
add exit_ok
add held_is 30 'no free place'
add held_is 31 'no priority'
add held_is 32 "request #140 comes first (this is #142's)"
add held_order_is '30 31 32'
expect "TC-002 MAX=1, one running: #30 \"no free place\", #31 \"no priority\", #32 \"request #140 comes first\", in that order" "$p"

# Held for other reasons: #40 factory-hold, #41 blocked by open #7, #42 of a request with two priority labels, #43 of a
# wont request; #44 of no request carries a priority label (a note, as with a free place). #1 runs.
fx_003() {
  new_fixture
  issues "$(elsewhere 7)" "$(iss 142 type:request,priority:must,priority:could)" "$(iss 143 type:request,priority:wont)" \
    "$(iss 40 type:use-case,factory-hold)" "$(iss 41 type:use-case owner $'## Blocked by\n\n- #7')" "$(iss 42 type:use-case)" \
    "$(iss 43 type:use-case)" "$(iss 44 type:use-case,priority:must)"
  subs '{"142": [42], "143": [43]}'
  in_dev 1
}
held_reasons() {
  add held_is 40 'label factory-hold'
  add held_is 41 'blocked by #7'
  add held_is 42 'conflicting priority labels'
  add held_is 43 "priority won't"
  add line_is "#44${TAB}note${TAB}priority only applies to requests"
  add not_reason 'no free place' 40 41 42 43
}
p=""
fx_003
MAX=2 pass
add exit_ok
held_reasons
fx_003
MAX=1 pass
add exit_ok
held_reasons
add one_held_line 40 41 42 43 44
expect "TC-003 no free place: factory-hold, blocked by, conflicting labels, won't and the priority note read as with a free place, none \"no free place\"" "$p"

echo "the usage limit"
# #24 waits for the usage limit (it takes a place), one place of two is free, #30 ready, #31 held.
new_fixture
issues "$(iss 30 type:use-case)" "$(iss 31 type:use-case,factory-hold)"
limit_waits 24
MAX=2 pass
p=""
add exit_ok
add queue_is 'queue: 1 of 2 in development, waiting for the usage limit'
add held_is 30 'waiting for the usage limit'
add held_is 31 'label factory-hold'
add nowhere 'no free place'
add launched_is ''
expect "TC-004 a free place and the usage limit awaited: #30 \"waiting for the usage limit\", #31 \"label factory-hold\", no order, nothing launched" "$p"

new_fixture
issues "$(iss 30 type:use-case)"
in_dev 1
limit_waits 24
MAX=2 pass
p=""
add exit_ok
add queue_is 'queue: 2 of 2 in development, waiting for the usage limit'
add held_is 30 'waiting for the usage limit'
add nowhere 'no free place'
expect "TC-005 no free place and the usage limit awaited: #30 \"waiting for the usage limit\", not \"no free place\"" "$p"

echo "awaited issues"
# #242 awaited by #228, itself blocked by open #10. #1 runs.
new_fixture
issues "$(elsewhere 10)" "$(iss 242 type:use-case owner $'## Blocked by\n\n- #10')" "$(iss 228 "$WAITING")"
in_dev 1
waits 228 242
MAX=1 pass
p=""
add exit_ok
add held_is 242 'blocked by #10; #228 wait for it'
add one_held_line 242
o=$p
f1
limit_waits 24
MAX=3 pass
p=""
add exit_ok
add held_is 242 'waiting for the usage limit; #228, #229 wait for it'
expect "TC-006 a held awaited #242 names its waiter (\"blocked by #10; #228 wait for it\"), and with the usage limit \"waiting for the usage limit; #228, #229 wait for it\"" "$o$p"

echo "no agent when nothing can be launched"
new_fixture
issues "$(iss 30 type:use-case)" "$(iss 31 type:use-case)" "$(iss 32 type:use-case)" "$(iss 33 type:use-case)" "$(iss 34 type:use-case)"
in_dev 1
MAX=1 pass
p=""
add exit_ok
add no_claude
add queue_is 'queue: 1 of 1 in development'
add held_order_is '30 31 32 33 34'
for n in 30 31 32 33 34; do add held_is "$n" 'no free place'; done
o=$p
new_fixture
issues "$(iss 30 type:use-case)" "$(iss 31 type:use-case)" "$(iss 32 type:use-case)" "$(iss 33 type:use-case)" "$(iss 34 type:use-case)"
limit_waits 24
MAX=3 pass
p=""
add exit_ok
add no_claude
add queue_is 'queue: 1 of 3 in development, waiting for the usage limit'
expect "TC-007 every place taken and five ready issues: no ranking agent and no probe, five \"no free place\" lines, no order; the same with the usage limit" "$o$p"

echo "a free place keeps the queue order"
new_fixture
issues "$(iss 30 type:use-case)" "$(iss 31 type:use-case)"
in_dev 1
echo '{"structured_output": {"order": [31, 30], "reasons": [{"issue": 31, "why": "it goes first"}]}}' >"$FIX/rank.json"
MAX=2 pass
p=""
add exit_ok
add launched_is 31
add queue_has 'order #31, #30'
add ranked_once
add nowhere 'no free place'
expect "TC-008 one free place, #30 and #31 ready, the agent ranks #31 first: #31 is launched, #30 is in the queue order, no \"no free place\"" "$p"

new_fixture
issues "$(iss 30 type:use-case)" "$(iss 31 type:use-case,factory-hold)"
in_dev 1
MAX=2 pass
p=""
add exit_ok
add launched_is 30
add held_is 31 'label factory-hold'
add nowhere 'no free place'
expect "TC-009 a free place, #30 ready and #31 held: #30 is launched, #31 \"label factory-hold\", no \"no free place\"" "$p"

echo "FACTORY_MAX_ACTIVE=0"
new_fixture
issues "$(iss 30 type:use-case)"
MAX=0 pass
p=""
add exit_ok
add queue_is 'queue: 0 of 0 in development'
add held_is 30 'no free place'
add launched_is ''
o=$p
new_fixture
issues "$(iss 30 type:use-case)"
limit_waits 24
MAX=0 pass
p=""
add exit_ok
add held_is 30 'waiting for the usage limit'
add launched_is ''
expect "TC-010 FACTORY_MAX_ACTIVE=0 and #30 ready: queue 0 of 0, #30 \"no free place\" (\"waiting for the usage limit\" during a limit), nothing launched" "$o$p"

echo "listing writes nothing"
f1
MAX=2 pass
p=""
add exit_ok
add writes_on 242 228 229
cp "$FIX/out" "$FIX/out.first"
MAX=2 pass
add exit_ok
add writes_on 242 228 229
add line_is "$F1_LINE"
add same_lines "$FIX/out.first"
expect "TC-011 F1 twice: no launch, comment, label or issue written for #242, #228, #229, and the lines are the same" "$p"

f1
MAX=2 pass --dry-run
p=""
add exit_ok
add no_writes
add queue_is 'queue: 2 of 2 in development'
add line_is "$F1_LINE"
cp "$FIX/out" "$FIX/out.dry"
MAX=2 pass
add exit_ok
add same_lines "$FIX/out.dry"
o=$p
f1
MAX=0 pass --dry-run
p=""
add exit_ok
add no_writes
add line_is "$F1_LINE"
expect "TC-012 --dry-run on F1: the same queue line and not launched lines as a real pass, nothing written; also with FACTORY_MAX_ACTIVE=0" "$o$p"

new_fixture
issues "$(iss 30 type:use-case)"
limit_waits 24
MAX=2 pass --dry-run
p=""
add exit_ok
add no_writes
add held_is 30 'waiting for the usage limit'
cp "$FIX/out" "$FIX/out.dry"
MAX=2 pass
add exit_ok
add same_lines "$FIX/out.dry"
expect "TC-013 --dry-run while the usage limit is awaited: #30 \"waiting for the usage limit\", as in a real pass, nothing written" "$p"

echo "unreadable data"
# #20 waits for split #151, whose sub-issues cannot be read; #30 is #151's sub-issue, so not awaited. #31 is blocked by
# #77, whose state cannot be read, and its native dependencies cannot be read either.
fx_014() {
  new_fixture
  issues "$(iss 151 type:use-case,factory:split)" "$(iss 20 "$WAITING")" "$(iss 30 type:use-case)" \
    "$(iss 31 type:use-case owner $'## Blocked by\n\n- #77')"
  subs '{"151": [30]}'
  waits 20 151
  touch "$FIX/subs-fail-151" "$FIX/fail-31" "$FIX/fail-77"
  in_dev 1
}
fx_014
MAX=2 pass
p=""
add exit_ok
add launched_is 30
add held_is 31 'blocked by #77'
fx_014
MAX=1 pass
add exit_ok
add held_is 30 'no free place'
add held_is 31 'blocked by #77'
expect "TC-014 no free place, the walk through #151 and the dependencies of #31 unreadable: #30 \"no free place\", #31 \"blocked by #77\" as with a free place, the pass exits 0" "$p"

echo "the order of the lines"
new_fixture
issues "$(iss 100 type:use-case)" "$(iss 30 type:use-case,factory-hold)" "$(iss 9 type:use-case)"
in_dev 1
MAX=1 pass
p=""
add exit_ok
add held_order_is '9 30 100'
add held_is 9 'no free place'
add held_is 30 'label factory-hold'
add held_is 100 'no free place'
o=$p
new_fixture
issues "$(iss 30 type:use-case,factory-hold)"
in_dev 1
MAX=1 pass
p=""
add exit_ok
add held_order_is 30
add queue_is 'queue: 1 of 1 in development'
expect "TC-015 #100, #30 (held) and #9 listed in that order in the file: the lines go #9, #30, #100; with no ready issue only the held line" "$o$p"

echo "issues left out on purpose"
new_fixture
issues "$(elsewhere 50)" "$(iss 60 type:request,priority:must)" "$(iss 30 type:use-case)"
in_dev 1
MAX=1 pass
p=""
add exit_ok
add no_held_line 50 60
add held_is 30 'no free place'
expect "TC-016 no free place: an untrusted author's issue and a request get no line, ready #30 does" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
