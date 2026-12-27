#!/usr/bin/env bash
# The focus moves on while the request in focus only waits for people (#212): core/bin/supervisor.mjs run as a
# process, one pass per run, against a fake gh that answers from a fixture (issues, runs, sub-issues, the comments of
# each issue) and logs every call, and a fake claude (probe and ranking agent). Then the documentation checks.
# Offline: no GitHub, no Claude.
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
TAB=$'\t'

# The fake gh. Fixture files in $FAKE_FIX: open.json (open issues, as `gh issue list --json` gives them), runs.json
# (factory runs), subs.json ({"<request>": [its sub-issues, in order]}, which also gives each issue's parent),
# comments-<n>.json (the comments of #n, as the REST API gives them; none when missing). A file fail-<n> makes the
# read of #n's comments fail as GitHub does when it errs. Every call is logged, one line, to $FAKE_FIX/calls; writes
# succeed and change nothing.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
fix=$FAKE_FIX
printf '%s\n' "$*" >>"$fix/calls"
case "$1 $2" in
  "run list") cat "$fix/runs.json"; exit 0 ;;
  "run view") echo '{"jobs": [{"name": "factory"}]}'; exit 0 ;;
  "issue list")
    label=""
    prev=""
    for a in "$@"; do [ "$prev" != --label ] || label=$a; prev=$a; done
    if [ -n "$label" ]; then jq --arg l "$label" '[.[] | select(any(.labels[]; .name == $l))]' "$fix/open.json"; else cat "$fix/open.json"; fi
    exit 0 ;;
  "issue view") jq --argjson n "$3" '([.[] | select(.number == $n) | {labels, state: "OPEN"}][0]) // {labels: [], state: "CLOSED"}' "$fix/open.json"; exit 0 ;;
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
    */comments\?*)
      [ ! -e "$fix/fail-$n" ] || { echo 'HTTP 502: Bad Gateway' >&2; exit 1; }
      if [ -f "$fix/comments-$n.json" ]; then cat "$fix/comments-$n.json"; else echo '[]'; fi ;;
    */events\?*) ;;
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
# The fake claude: the ranking agent fails (the queue goes by sub-issue order, then age); the probe prints the nonce
# it reads, as on a working runner.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  if [ "$a" = --json-schema ]; then cat >/dev/null; echo 'ranking agent down' >&2; exit 1; fi
done
cat .factory-probe
EOF
chmod +x "$BIN/gh" "$BIN/claude"

FIX=""
new_fixture() { FIX=$(mktemp -d "$TMP/fix.XXXXXX"); mkdir "$FIX/work"; echo '[]' >"$FIX/runs.json"; echo '{}' >"$FIX/subs.json"; : >"$FIX/calls"; }
iss() { # iss <number> [labels, comma-separated]: one open issue by the owner
  jq -nc --argjson n "$1" --arg l "${2:-}" \
    '{number: $n, title: "Issue \($n)", body: "", labels: ($l | split(",") | map(select(length > 0)) | map({name: .})), author: {login: "owner"}, createdAt: "2026-11-01T00:00:00Z"}'
}
issues() { printf '%s\n' "$@" | jq -s . >"$FIX/open.json"; }
subs() { printf '%s\n' "$1" >"$FIX/subs.json"; }
relabel() { # relabel <issue> <labels, comma-separated>
  jq --argjson n "$1" --arg l "$2" 'map(if .number == $n then .labels = ($l | split(",") | map({name: .})) else . end)' "$FIX/open.json" >"$FIX/o.json" &&
    mv "$FIX/o.json" "$FIX/open.json"
}
close_issue() { jq --argjson n "$1" 'map(select(.number != $n))' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"; }
running() { # running <issue>...: a factory run of each is in progress (the only runs), so each takes a place
  printf '%s\n' "$@" | jq -s 'to_entries | map({databaseId: (.key + 1), displayTitle: "factory #\(.value)", status: "in_progress",
    conclusion: null, createdAt: "2026-11-01T00:00:00Z", updatedAt: "2026-11-01T00:00:00Z"})' >"$FIX/runs.json"
}
comment() { # comment <created at> <body lines>...: one comment of the owner's token, as JSON
  jq -nc --arg at "$1" --arg b "$(printf '%s\n' "${@:2}")" '{user: {login: "owner"}, body: $b, created_at: $at}'
}
asks() { # asks <issue>: the factory stopped #n with functional questions for the owner
  comment 2026-11-01T00:00:00Z '<!-- agent-factory -->' '<!-- factory-stop {"reason":"questions","stage":"spec","round":0} -->' \
    'Questions for the owner.' | jq -s . >"$FIX/comments-$1.json"
}
gave_up() { # gave_up <issue>: #n stopped with an error, and the supervisor gave up on it
  { comment 2026-11-01T00:00:00Z '<!-- agent-factory -->' '<!-- factory-stop {"reason":"error","stage":"implement","round":1} -->' 'The run failed.'
    comment 2026-11-01T01:00:00Z '<!-- agent-factory -->' \
      '<!-- factory-supervisor {"action":"give-up","reason":"error","progress":"implement/1"} -->' 'The supervisor stops retrying.'
  } | jq -s . >"$FIX/comments-$1.json"
}
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $FIX/out, exit code in $FIX/rc
  : >"$FIX/calls"
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    node "$ROOT/core/bin/supervisor.mjs" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
writes() { grep -E '^(issue (comment|edit|close|create)|label create|workflow run)( |$)' "$FIX/calls"; }
# The issues launched: dispatches of the factory workflow, with the issue number as input.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$FIX/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
launched_is() { [ "$(launched)" = "$1" ] || echo "launched '$(launched)', expected '$1'"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
writes_on() { # writes_on <number>...: the write calls that name one of these issues
  local re
  re=$(IFS='|'; echo "$*")
  writes | grep -wE "$re" | sed 's/^/write call: /'
}
line_of() { grep -nE "^#$1${TAB}" "$FIX/out"; } # the summary lines of issue #n, with their line numbers
has_line() { # has_line <n> <text>: a summary line of #n contains the text
  line_of "$1" | grep -qF -- "$2" || printf 'no summary line of #%s with "%s"; the summary:\n%s\n' "$1" "$2" "$(cat "$FIX/out")"
}
summary_line() { # summary_line <text>: the summary has this exact line
  grep -qxF -- "$1" "$FIX/out" || printf 'the summary has no line "%s":\n%s\n' "$1" "$(cat "$FIX/out")"
}
no_wait_line() { ! grep -qF 'waits for the owner' "$FIX/out" || printf 'the summary has a "waits for the owner" line:\n%s\n' "$(grep -F 'waits for the owner' "$FIX/out")"; }
queue_has() { grep -E '^queue:' "$FIX/out" | grep -qF -- "$1" || printf 'the queue line does not show "%s": %s\n' "$1" "$(grep -E '^queue:' "$FIX/out")"; }

WAITS_LINE='request #118 waits for the owner (#196, #193, #134); next: request #122'

# Request #118 (must): #196 asks questions, #193 and #134 were given up, nothing else ready. Request #122 (must): ready
# #145. The issues are listed in another order than by number.
owner_waits() {
  new_fixture
  issues "$(iss 118 type:request,priority:must)" "$(iss 134 type:use-case,factory:needs-human)" "$(iss 196 type:use-case,factory:spec)" \
    "$(iss 193 type:use-case,factory:needs-human)" "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case)"
  subs '{"118": [134, 196, 193], "122": [145]}'
  asks 196
  gave_up 193
  gave_up 134
}

echo "the request in focus only waits for the owner"
owner_waits
pass
p=""
add exit_ok
add launched_is 145
expect "TC-002 a pass launches #145 of request #122 and none of #196, #193, #134" "$p"
p=""
add summary_line "$WAITS_LINE"
expect "TC-002 the summary has the line \"$WAITS_LINE\", issues highest number first" "$p"

owner_waits
pass
p=""
add exit_ok
add launched_is 145
add writes_on 196 193 134 118
expect "TC-028 moving the focus away from #118 writes nothing on #196, #193, #134 or #118: no label, comment, close or edit" "$p"

owner_waits
relabel 145 type:use-case,factory-hold
pass
p=""
add exit_ok
add launched_is ''
add summary_line 'request #118 waits for the owner (#196, #193, #134); next: none'
expect "TC-004 when the other request's only use case is held, nothing is launched and the line ends \"next: none\"" "$p"

owner_waits
close_issue 145
close_issue 122
pass
p=""
add exit_ok
add launched_is ''
add summary_line 'request #118 waits for the owner (#196, #193, #134); next: none'
expect "TC-004 with no other request at all, nothing is launched and the line ends \"next: none\"" "$p"

owner_waits
pass --dry-run
p=""
add exit_ok
add summary_line "$WAITS_LINE"
add no_writes
expect "TC-023 --dry-run prints \"$WAITS_LINE\" and writes nothing: no launch, label, comment or edit" "$p"

echo "a request with work keeps the focus"
# Request #118: #196 asks questions, #150 is ready. Request #122: ready #145.
with_ready() {
  new_fixture
  issues "$(iss 118 type:request,priority:must)" "$(iss 196 type:use-case,factory:spec)" "$(iss 150 type:use-case)" \
    "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case)"
  subs '{"118": [196, 150], "122": [145]}'
  asks 196
}
with_ready
pass --dry-run
p=""
add exit_ok
add has_line 145 'request #118 comes first'
add no_wait_line
add no_writes
expect "TC-011 --dry-run lists #145 \"request #118 comes first\" and has no \"waits for the owner\" line" "$p"
with_ready
pass
p=""
add exit_ok
add launched_is 150
add no_wait_line
expect "TC-011 a pass launches #150 of request #118 and has no \"waits for the owner\" line" "$p"

new_fixture
issues "$(iss 118 type:request,priority:must)" "$(iss 129 type:use-case,factory:implement)" "$(iss 196 type:use-case,factory:spec)" \
  "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case)"
subs '{"118": [129, 196], "122": [145]}'
asks 196
touch "$FIX/fail-129"
MAX=2 pass
p=""
add exit_ok
add launched_is ''
add has_line 145 'request #118 comes first'
expect "TC-015 when the state of #129 cannot be read, the pass ends normally, #118 keeps the focus and #145 is not launched" "$p"

echo "the request that waited takes the focus back by rank"
# Pass 1: #118 waits for the owner, its use case #150 is held; #122 has #145 and #146. Then #145 runs, the owner answers
# #196, which is resumed (runs), and releases #150. One place is free in each pass.
focus_back() {
  new_fixture
  issues "$(iss 118 type:request,priority:must)" "$(iss 196 type:use-case,factory:spec)" "$(iss 193 type:use-case,factory:needs-human)" \
    "$(iss 134 type:use-case,factory:needs-human)" "$(iss 150 type:use-case,factory-hold)" \
    "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case)" "$(iss 146 type:use-case)"
  subs '{"118": [196, 193, 134, 150], "122": [145, 146]}'
  asks 196
  gave_up 193
  gave_up 134
}
focus_back
MAX=1 pass
first=$(launched)
relabel 145 type:use-case,factory:implement
relabel 150 type:use-case
running 145 196
MAX=3 pass
second=$(launched)
p=""
add exit_ok
[ "$first $second" = "145 150" ] || p+="launched in pass 1 then pass 2: '$first' then '$second', expected '145' then '150'"$'\n'
add has_line 146 'request #118 comes first'
kept=$FIX
new_fixture
cp "$kept"/*.json "$FIX/"
MAX=3 pass
add exit_ok
[ "$(launched)" = 150 ] || p+="pass 2 with a fresh state directory launched '$(launched)', expected '150'"$'\n'
expect "TC-019 #145 is launched first; once #196 is resumed, #150 of #118 goes before #146 of #122, with or without state from pass 1" "$p"

# #145 of #122 runs throughout; the focus moves to #122 while #118 waits, back to #118 once #196 runs, and away again.
new_fixture
issues "$(iss 118 type:request,priority:must)" "$(iss 196 type:use-case,factory:spec)" "$(iss 150 type:use-case,factory-hold)" \
  "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case,factory:implement)" "$(iss 146 type:use-case)"
subs '{"118": [196, 150], "122": [145, 146]}'
asks 196
p=""
seq=()
running 145
MAX=2 pass
add exit_ok
add writes_on 145
seq+=("$(launched)")
relabel 150 type:use-case
running 145 196
MAX=3 pass
add exit_ok
add writes_on 145
seq+=("$(launched)")
relabel 150 type:use-case,factory-hold
running 145
MAX=2 pass
add exit_ok
add writes_on 145
seq+=("$(launched)")
[ "${seq[*]}" = "146 150 146" ] || p+="launched pass after pass: '${seq[*]}', expected '146 150 146'"$'\n'
expect "TC-020 moving the focus back and forth over three passes never stops, labels or comments on running #145" "$p"

echo "places in development"
# #118 waits for the owner with three issues; #145 of #122 runs, #146 is ready.
busy_fixture() {
  new_fixture
  issues "$(iss 118 type:request,priority:must)" "$(iss 196 type:use-case,factory:spec)" "$(iss 193 type:use-case,factory:needs-human)" \
    "$(iss 134 type:use-case,factory:needs-human)" "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case,factory:implement)" \
    "$(iss 146 type:use-case)" "$(iss 147 type:use-case)"
  subs '{"118": [196, 193, 134], "122": [145, 146, 147]}'
  asks 196
  gave_up 193
  gave_up 134
  running 145
}
busy_fixture
MAX=1 pass
p=""
add exit_ok
add launched_is ''
add queue_has 'queue: 1 of 1 in development'
expect "TC-025 with FACTORY_MAX_ACTIVE=1 and #145 running, nothing is launched: the issues of #118 that wait take no place" "$p"

busy_fixture
relabel 147 type:use-case,factory:implement
running 145 147
MAX=2 pass
p=""
add exit_ok
add launched_is ''
add queue_has 'queue: 2 of 2 in development'
expect "TC-025 with FACTORY_MAX_ACTIVE=2 and #145 and #147 running, both count and nothing is launched" "$p"

busy_fixture
MAX=1 pass
p=""
add exit_ok
add no_wait_line
expect "TC-022 with no free place the queue lines are not shown: no \"waits for the owner\" line" "$p"

new_fixture
issues "$(iss 118 type:request,priority:must)" "$(iss 196 type:use-case,factory:spec)" "$(iss 193 type:use-case,factory:needs-human)" \
  "$(iss 122 type:request,priority:must)" "$(iss 145 type:use-case)" "$(iss 146 type:use-case)" "$(iss 147 type:use-case)"
subs '{"118": [196, 193], "122": [145, 146, 147]}'
asks 196
gave_up 193
MAX=2 pass
p=""
add exit_ok
add launched_is '145 146'
expect "TC-026 with FACTORY_MAX_ACTIVE=2 and #118 waiting for the owner, exactly #145 and #146 of #122 are launched" "$p"

echo "documentation"
section=$(awk '/^\*\*One request at a time\.\*\*/ {on = 1; print; next} on && /^(\*\*|## )/ {exit} on' core/docs/WORKFLOW.md)
p=""
[ -n "$section" ] || p+="core/docs/WORKFLOW.md has no paragraph **One request at a time.**"$'\n'
grep -qiE 'passes to the next request' <<<"$section" || p+="the section does not say the focus passes to the next request"$'\n'
grep -qiE 'waits? for a person' <<<"$section" || p+="the section does not say while every open issue of the request in focus waits for a person"$'\n'
grep -qiE 'comes back|takes the focus back' <<<"$section" || p+="the section does not say the focus comes back once the request has work again"$'\n'
grep -qF -- "$WAITS_LINE" <<<"$section" || p+="the section does not show the summary line: $WAITS_LINE"$'\n'
expect "TC-029 WORKFLOW.md, One request at a time, says the focus passes on while the request only waits for a person, comes back, and shows the line" "$p"

header=$(awk '!/^(\/\/|#!)/ {exit} {sub(/^\/\/ ?/, ""); print}' core/bin/supervisor.mjs | tr '\n' ' ' | tr -s ' ')
p=""
grep -qiE 'passes to the next request' <<<"$header" || p+="the header comment does not say the focus passes to the next request"$'\n'
grep -qiE 'waits? for (a person|people)' <<<"$header" || p+="the header comment does not say while the request in focus only waits for people"$'\n'
grep -qiE 'comes back|takes the focus back' <<<"$header" || p+="the header comment does not say the focus comes back once the request has work again"$'\n'
! grep -qiE 'no issue left in the factory' <<<"$header" || p+="the header comment still says the focus holds until the request has no issue left in the factory"$'\n'
expect "TC-030 the header comment of supervisor.mjs says the focus passes on while the request only waits for people and comes back" "$p"

# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE="The queue no longer stands still while the request in focus only waits for the owner: the supervisor launches the next request's work, and the first request takes the focus back once it has work again."
p=""
frags=()
for f in changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$SENTENCE" "$f" && frags+=("$f")
done
[ "${#frags[@]}" -gt 0 ] || grep -qF -- "$SENTENCE" CHANGELOG.md || p+="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"$'\n'
for f in "${frags[@]}"; do o=$(tools/release.sh check "$f") || p+="$o"$'\n'; done
expect "TC-031 the changelog says the queue no longer stands still while the request in focus only waits for the owner, in a well-formed fragment" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
