#!/usr/bin/env bash
# The supervisor queue ordered and gated by the MoSCoW priority of requests (#90): core/bin/supervisor.mjs run as a
# process, one pass per run, against a fake gh that answers from a fixture and logs every call, and a fake claude
# (probe and ranking agent). Then the documentation checks. Offline: no GitHub, no Claude.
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
# (factory runs), subs.json ({"<request>": [its sub-issues, in order]}, which also gives each issue's parent).
# Every call is logged, one line, to $FAKE_FIX/calls; writes succeed and change nothing, except that the body of each
# issue comment is kept in comment-<n>. A file refuse-dispatch (any issue) or refuse-dispatch-<n> makes the dispatch
# of the factory workflow fail as GitHub refuses it.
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
  "issue comment") cat >>"$fix/comment-$3"; exit 0 ;;
  "issue create") cat >/dev/null; exit 0 ;;
  "issue edit"|"issue close"|"label create") exit 0 ;;
  "workflow run")
    n=$(printf '%s\n' "$@" | sed -n 's/^issue=\([0-9]*\)$/\1/p' | head -1)
    if [ -e "$fix/refuse-dispatch" ] || [ -e "$fix/refuse-dispatch-$n" ]; then
      echo 'HTTP 403: Resource not accessible by personal access token (https://api.github.com/repos/o/r/actions/workflows/factory.yml/dispatches)' >&2
      exit 1
    fi
    exit 0 ;;
esac
if [ "$1" = api ]; then
  path=$2
  [ "$path" = --paginate ] && path=$3
  n=${path#repos/o/r/issues/}
  n=${n%%/*}
  n=${n%%\?*}
  case $path in
    */comments\?*) echo '[]' ;;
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
# The fake claude: the ranking agent answers $FAKE_FIX/ranking.json, or fails when there is none; the probe prints the
# nonce it reads, as on a working runner.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  if [ "$a" = --json-schema ]; then
    cat >/dev/null
    [ -f "$FAKE_FIX/ranking.json" ] || { echo 'ranking agent down' >&2; exit 1; }
    cat "$FAKE_FIX/ranking.json"
    exit 0
  fi
done
cat .factory-probe
EOF
chmod +x "$BIN/gh" "$BIN/claude"

FIX=""
PASS_ENV=() # VAR=value settings of the next passes
new_fixture() { FIX=$(mktemp -d "$TMP/fix.XXXXXX"); mkdir "$FIX/work"; echo '[]' >"$FIX/runs.json"; echo '{}' >"$FIX/subs.json"; : >"$FIX/calls"; }
iss() { # iss <number> [labels, comma-separated] [title]: one open issue by the owner
  jq -nc --argjson n "$1" --arg l "${2:-}" --arg t "${3:-Issue $1}" \
    '{number: $n, title: $t, body: "", labels: ($l | split(",") | map(select(length > 0)) | map({name: .})), author: {login: "owner"}, createdAt: "2026-11-01T00:00:00Z"}'
}
issues() { printf '%s\n' "$@" | jq -s . >"$FIX/open.json"; }
subs() { printf '%s\n' "$1" >"$FIX/subs.json"; }
running() { # running <issue>: a factory run of that issue is in progress, so it takes a place
  jq -n --argjson n "$1" '[{databaseId: 1, displayTitle: "factory #\($n)", status: "in_progress", conclusion: null,
    createdAt: "2026-11-01T00:00:00Z", updatedAt: "2026-11-01T00:00:00Z"}]' >"$FIX/runs.json"
}
relabel() { # relabel <issue> <labels, comma-separated>
  jq --argjson n "$1" --arg l "$2" 'map(if .number == $n then .labels = ($l | split(",") | map({name: .})) else . end)' "$FIX/open.json" >"$FIX/o.json" &&
    mv "$FIX/o.json" "$FIX/open.json"
}
close_issue() { jq --argjson n "$1" 'map(select(.number != $n))' "$FIX/open.json" >"$FIX/o.json" && mv "$FIX/o.json" "$FIX/open.json"; }
run_of() { # run_of <issue> <status> <conclusion|null> <minutes ago>: the only factory run, created that long ago
  local at
  at=$(date -u -d "-$4 minutes" +%Y-%m-%dT%H:%M:%SZ)
  jq -n --argjson n "$1" --arg s "$2" --argjson c "$3" --arg at "$at" \
    '[{databaseId: 1, displayTitle: "factory #\($n)", status: $s, conclusion: $c, createdAt: $at, updatedAt: $at}]' >"$FIX/runs.json"
}
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $FIX/out, exit code in $FIX/rc
  : >"$FIX/calls"
  rm -f "$FIX"/comment-*
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    ${PASS_ENV[@]+"${PASS_ENV[@]}"} node "$ROOT/core/bin/supervisor.mjs" "$@" >"$FIX/out" 2>"$FIX/err")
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
label_writes() { grep -E '^(issue edit .*--(add|remove)-label|label create)( |$)' "$FIX/calls" | sed 's/^/label write: /'; }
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
queue_has() { grep -E '^queue:' "$FIX/out" | grep -qF -- "$1" || printf 'the queue line does not show "%s": %s\n' "$1" "$(grep -E '^queue:' "$FIX/out")"; }

echo "a won't request"
wont_fixture() {
  new_fixture
  issues "$(iss 121 type:request,priority:wont)" "$(iss 1211 type:use-case)" "$(iss 1212 type:use-case)"
  subs '{"121": [1211, 1212]}'
}
wont_fixture
pass
p=""
add exit_ok
add writes_on 121 1211 1212
expect "TC-010 a pass leaves a wont request open and untouched, and launches none of its use cases" "$p"

wont_fixture
pass
p=""
add writes_on 1211 1212
relabel 121 type:request,priority:should
pass
add exit_ok
add queue_has '#1211 (should)'
add launched_is 1211
expect "TC-011 a wont request relabelled should has its first use case launched at the next pass" "$p"

echo "one use case on hold"
new_fixture
order=(1185 1181 1183 1182 1184 1186 1187 1188 1189 1190)
list=("$(iss 118 type:request,priority:should)")
for n in "${order[@]}"; do
  if [ "$n" = 1183 ]; then list+=("$(iss 1183 type:use-case,factory-hold 'FDN docs')"); else list+=("$(iss "$n" type:use-case)"); fi
done
issues "${list[@]}"
subs '{"118": [1185, 1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189, 1190]}'
# The ranking agent puts them in reverse number order: the sub-issue order still wins.
jq -n '{structured_output: {order: [1190, 1189, 1188, 1187, 1186, 1185, 1184, 1183, 1182, 1181], reasons: []}}' >"$FIX/ranking.json"
seq_launched=()
p=""
for _ in 1 2 3 4 5 6 7 8 9 10; do
  pass
  add exit_ok
  l=$(launched)
  [ -n "$l" ] || break
  seq_launched+=("$l")
  close_issue "$l" # developed and merged before the next pass
done
[ "${seq_launched[*]}" = "1185 1181 1182 1184 1186 1187 1188 1189 1190" ] ||
  p+="launched in order: ${seq_launched[*]}; expected 1185 1181 1182 1184 1186 1187 1188 1189 1190"$'\n'
add has_line 1183 'label factory-hold'
expect "TC-018 pass after pass, the nine use cases without the hold are launched in sub-issue order, never FDN docs" "$p"

echo "a request in the factory keeps the focus"
new_fixture
issues "$(iss 118 type:request,priority:could)" "$(iss 1181 type:use-case,factory:implement)" "$(iss 1182 type:use-case)" \
  "$(iss 119 type:request,priority:must)" "$(iss 1191 type:use-case)"
subs '{"118": [1181, 1182], "119": [1191]}'
running 1181
MAX=2 pass
p=""
add exit_ok
add launched_is 1182
add writes_on 1181 118 119 1191
expect "TC-026 a pass launches #1182 of the request in focus and touches nothing of #1181, #118, #119 or #1191" "$p"

new_fixture
issues "$(iss 118 type:request,priority:must)" "$(iss 1181 type:use-case,factory:implement)" "$(iss 1182 type:use-case)" "$(iss 1183 type:use-case)"
subs '{"118": [1181, 1182, 1183]}'
running 1181
MAX=2 pass
close_issue 1182 # launched by the first pass, developed and merged
relabel 118 type:request,priority:wont
MAX=2 pass
p=""
add exit_ok
add writes_on 1181 118
add launched_is ''
expect "TC-041 a request relabelled wont between passes: its issue in development is untouched, its other use cases are not launched" "$p"

echo "the dry run"
new_fixture
issues "$(iss 118 type:request,priority:could)" "$(iss 1181 type:use-case)" "$(iss 119 type:request,priority:must)" "$(iss 1191 type:use-case)"
subs '{"118": [1181], "119": [1191]}'
pass --dry-run
queue_before_held() { # the queue line comes before the not-launched line of #1181
  local q h
  q=$(grep -nE '^queue:' "$FIX/out" | cut -d: -f1)
  h=$(line_of 1181 | grep -F 'not launched' | cut -d: -f1)
  if [ -z "$q" ] || [ -z "$h" ] || [ "$q" -ge "$h" ]; then echo "the queue line does not come before the line of #1181"; fi
}
p=""
add exit_ok
add queue_has '#1191 (must)'
add has_line 1181 'not launched'
add has_line 1181 'request #119 comes first'
add queue_before_held
add no_writes
expect "TC-033 --dry-run shows #1191 (must) next and #1181 held by request #119, and writes nothing" "$p"

relabel 119 type:request,priority:wont
pass --dry-run
p=""
add exit_ok
add has_line 1191 "priority won't"
add queue_has '#1181 (could)'
add no_writes
expect "TC-034 after the must request becomes wont, --dry-run lists its use case \"priority won't\" and #1181 next" "$p"

new_fixture
issues "$(iss 200 type:request)" "$(iss 2001 type:use-case)" \
  "$(iss 300 type:request,priority:must,priority:could)" "$(iss 3001 type:use-case)" \
  "$(iss 400 type:request,priority:should)" "$(iss 4001 type:use-case,factory-hold)" "$(iss 4002 type:use-case)" \
  "$(iss 500 priority:high)"
subs '{"200": [2001], "300": [3001], "400": [4001, 4002]}'
pass --dry-run
p=""
add exit_ok
add has_line 2001 'no priority'
add has_line 3001 'conflicting priority labels'
add has_line 4001 'label factory-hold'
add has_line 500 'priority only applies to requests'
add no_writes
expect "TC-035 --dry-run shows every exclusion reason on its issue's line, exits 0 and writes nothing" "$p"

new_fixture
issues "$(iss 118 type:request,priority:should)" "$(iss 1181 type:use-case,factory:implement)" "$(iss 1182 type:use-case)" \
  "$(iss 200 type:request)" "$(iss 2001 type:use-case)"
subs '{"118": [1181, 1182], "200": [2001]}'
running 1181
pass --dry-run
no_order() { if grep -qE '^queue:.*order' "$FIX/out"; then echo "a queue order with no free place: $(grep -E '^queue:' "$FIX/out")"; fi; }
# Since #277 the issues not launched are listed also with no free place.
whole_line() { grep -qxF -- "$1" "$FIX/out" || printf 'no summary line "%s":\n%s\n' "$1" "$(cat "$FIX/out")"; }
p=""
add exit_ok
add no_order
add whole_line "#1182${TAB}not launched${TAB}no free place"
add whole_line "#2001${TAB}not launched${TAB}no priority"
add no_writes
expect "TC-036 with no free place, --dry-run prints no queue order, lists #1182 \"no free place\" and #2001 \"no priority\", and writes nothing" "$p"

new_fixture
issues "$(iss 118 type:request,priority:must)" "$(iss 1181 type:use-case)" "$(iss 1182 type:use-case)"
subs '{"118": [1181, 1182]}'
pass --dry-run
by_age() { grep -qF 'queue goes by age' "$FIX/out" || printf 'the summary does not say the queue goes by age:\n%s\n' "$(cat "$FIX/out")"; }
p=""
add exit_ok
add by_age
add queue_has '#1181 (must), #1182 (must)'
expect "TC-006 when the ranking agent fails, the summary says the queue goes by age, in priority and sub-issue order" "$p"

echo "#92: the supervisor launches by dispatch, and labels start nothing"
in_factory_line() { # #n got a decision line (none, relaunch, repair, give-up): the pass took it as an issue in the factory
  ! grep -qE "^#$1${TAB}(none|relaunch|repair|give-up)${TAB}" "$FIX/out" || printf 'the pass took #%s as an issue in the factory:\n%s\n' "$1" "$(line_of "$1")"
}
summary_has() { grep -qF -- "$1" "$FIX/out" || printf 'the summary does not say "%s":\n%s\n' "$1" "$(cat "$FIX/out")"; }
is() { [ "$2" = "$3" ] || printf '%s: %s, expected %s\n' "$1" "${2:-(nothing)}" "${3:-(nothing)}"; }

ai_dev_fixture() { # #42 labelled ai-dev only, loose; request #118 must, with its use case #1181
  new_fixture
  issues "$(iss 42 ai-dev)" "$(iss 118 type:request,priority:must)" "$(iss 1181 type:use-case)"
  subs '{"118": [1181]}'
}
ai_dev_fixture
pass
p=""
add exit_ok
add launched_is 1181
add label_writes
expect "TC-002 a pass with #42 labelled ai-dev and request #118 must dispatches the use case #1181, not the request, and writes no label" "$p"
p=""
add in_factory_line 42
expect "TC-002 #42, labelled ai-dev with no stage label, is not taken as an issue in the factory" "$p"

one_use_case() { # request #119 must with its only use case #120
  new_fixture
  issues "$(iss 119 type:request,priority:must)" "$(iss 120 type:use-case)"
  subs '{"119": [120]}'
}
launch_comments() { # the launch comments posted on #n
  [ -f "$FIX/comment-$1" ] || { echo 0; return; }
  grep -cF '<!-- factory-supervisor {"action":"launch"} -->' "$FIX/comment-$1" || true
}
has_comment_text() { # the launch comment on #n has the supervisor's usual text
  grep -qF 'The supervisor starts the agent factory on this issue' "$FIX/comment-$1" 2>/dev/null ||
    printf 'the comment on #%s lacks the launch text:\n%s\n' "$1" "$(cat "$FIX/comment-$1" 2>/dev/null)"
}
one_use_case
pass
p=""
add exit_ok
add launched_is 120
expect "TC-005 the supervisor launches ready use case #120 of a must request with one dispatch of factory.yml, issue 120" "$p"
p=""
add is "launch comments on #120" "$(launch_comments 120)" 1
add is "issue comments posted" "$(grep -cE '^issue comment ' "$FIX/calls")" 1
add has_comment_text 120
expect "TC-005 it posts one launch comment, on #120, with the supervisor's usual text" "$p"
p=""
add label_writes
expect "TC-005 launching #120 adds no label" "$p"

one_use_case
pass
first=$(launched)
run_of 120 queued null 2
pass
p=""
add exit_ok
add is "launched by pass 1" "$first" 120
add launched_is ''
add is "launch comments on #120 in pass 2" "$(launch_comments 120)" 0
add has_line 120 'a run is queued or in progress'
expect "TC-006 #120, launched by pass 1 and its run still queued, is neither dispatched nor commented again by pass 2" "$p"

one_use_case
run_of 120 in_progress null 10
pass
p=""
add exit_ok
add launched_is ''
expect "TC-006 #120 with its dispatched run in progress, still without a stage label, is not dispatched again" "$p"

# #120's queued run holds the only place (FACTORY_MAX_ACTIVE=1), though #120 has no stage label yet: #121 waits.
new_fixture
issues "$(iss 119 type:request,priority:must)" "$(iss 120 type:use-case)" "$(iss 121 type:use-case)"
subs '{"119": [120, 121]}'
run_of 120 queued null 2
pass
p=""
add exit_ok
add launched_is ''
add queue_has 'queue: 1 of 1 in development'
expect "TC-006 with MAX=1 and #120's dispatched run queued, a second ready use case #121 is not launched and the queue shows 1 of 1 in development" "$p"

one_use_case
run_of 120 completed '"failure"' 5
pass
p=""
add exit_ok
add launched_is ''
add has_line 120 'its run started less than 15 minutes ago'
expect "TC-006 #120 whose run ended 5 minutes ago without a stage label waits for the 15 minutes a launched issue gets" "$p"

one_use_case
run_of 120 completed '"failure"' 60
pass
p=""
add exit_ok
add launched_is 120
expect "TC-006 #120 whose run ended an hour ago without a stage label is launched again, as a candidate" "$p"

one_use_case
touch "$FIX/refuse-dispatch"
pass
p=""
add exit_ok
add summary_has 'launch of #120 failed'
expect "TC-007 when GitHub refuses the dispatch of #120, the pass ends normally and its summary says launch of #120 failed" "$p"
rm -f "$FIX/refuse-dispatch"
pass
p=""
add exit_ok
add launched_is 120
expect "TC-007 the next pass, with the dispatch working, dispatches #120" "$p"

new_fixture
issues "$(iss 119 type:request,priority:must)" "$(iss 120 type:use-case)" "$(iss 121 type:use-case)"
subs '{"119": [120, 121]}'
touch "$FIX/refuse-dispatch-120"
MAX=2 pass
dispatched_121() { launched | grep -qw 121 || printf 'no dispatch of #121: %s\n' "$(grep -E '^workflow run' "$FIX/calls")"; }
p=""
add exit_ok
add summary_has 'launch of #120 failed'
add dispatched_121
expect "TC-007 a refused dispatch of #120 does not keep the pass from launching #121 and reporting both" "$p"

# The supervisor off: its workflow's job does not run, and nothing else dispatches the factory or starts it on a label.
p=""
sup_job=$(awk '/^  supervisor:/ {on = 1; next} on && /^  [a-z]/ {exit} on' templates/github/workflows/factory-supervisor.yml)
grep -qF "vars.FACTORY_SUPERVISOR != 'off'" <<<"$sup_job" || p+="the supervisor job of factory-supervisor.yml does not stop with FACTORY_SUPERVISOR=off"$'\n'
p+=$(grep -nE 'workflow run[^|]*[^-]factory\.yml' templates/github/workflows/*.yml | sed 's/^/a workflow dispatches the factory: /')
awk '/^on:/ {on = 1; next} on && /^[^ #]/ {exit} on' templates/github/workflows/factory.yml | grep -qE '^  issues:|labeled' &&
  p+="factory.yml still starts on a label event"$'\n'
expect "TC-008 with the supervisor off, no workflow dispatches the factory and no label starts it: only a dispatch or factory run do" "$p"

base_bug_fixture() { # owner request #118 must with #1181 ready; base bug #133 of AI request #130 (must)
  new_fixture
  issues "$(iss 118 type:request,priority:must)" "$(iss 1181 type:use-case)" "$(iss 130 type:ai-request,priority:must)" \
    "$(iss 133 base-bug,type:technical)"
  subs '{"118": [1181], "130": [133]}'
}
base_bug_fixture
pass
p=""
add exit_ok
add launched_is 133
add label_writes
expect "TC-015 with base bug #133 open and request #118 must ready, the pass dispatches the base bug first and not #1181" "$p"
close_issue 133
pass
p=""
add exit_ok
add launched_is 1181
expect "TC-015 once the base bug is closed, the next pass dispatches #1181" "$p"

split_fixture() { # request #89 must; its use case #120 split (factory:split) into the sub-issues #200 and #201
  new_fixture
  issues "$(iss 89 type:request,priority:must)" "$(iss 120 type:use-case,factory:split)" "$(iss 200 type:technical)" "$(iss 201 type:technical)"
  subs '{"89": [120], "120": [200, 201]}'
}
split_fixture
pass
p=""
add exit_ok
add launched_is 200
add label_writes
expect "TC-017 the pass after a split dispatches the first sub-issue #200 of the request in focus, with no label added" "$p"
relabel 89 type:request,priority:wont
pass
p=""
add exit_ok
add launched_is ''
expect "TC-017 the split sub-issues of a request relabelled wont are not launched" "$p"

foo_fixture() { new_fixture; issues "$(iss 60 foo)" "$(iss 61 bug)"; }
foo_fixture
pass
cp "$FIX/calls" "$TMP/calls-without"; tail -n +2 "$FIX/out" >"$TMP/out-without"
foo_fixture
PASS_ENV=(FACTORY_LABEL=foo)
pass
PASS_ENV=()
p=""
add exit_ok
d=$(diff "$TMP/calls-without" "$FIX/calls") || p+="the GitHub calls differ with FACTORY_LABEL=foo:"$'\n'"$d"$'\n'
d=$(diff "$TMP/out-without" <(tail -n +2 "$FIX/out")) || p+="the summary differs with FACTORY_LABEL=foo:"$'\n'"$d"$'\n'
add label_writes
expect "TC-020 with FACTORY_LABEL=foo and #60 labelled foo, a pass makes the same calls and decisions as without the variable" "$p"

echo "documentation"
# The files that must not mention the old labels, the owner's page docs/OPERATING.md among them (#133).
# The migration to request priorities (#94) maps the old labels: its script and the "## … 1.2" section of
# UPDATING.md (found as the #94 TC-026 check in tests/static.test.sh finds it) name them on purpose.
OLD_LABEL_PATHS=(core README.md skills templates docs/OPERATING.md)
old_labels() { grep -rnE --exclude=priority-migration.sh --exclude=UPDATING.md 'priority:(high|low)' "${OLD_LABEL_PATHS[@]}"; }
p=$(old_labels)
p+=$(awk '/^## / {mig = ($0 ~ /1\.2(\.0)?([^0-9.]|$)/)} !mig && /priority:(high|low)/ {print FILENAME ":" FNR ":" $0}' core/docs/UPDATING.md)
expect "TC-038 #133 TC-006 core/, README.md, skills/, templates/ and docs/OPERATING.md no longer mention priority:high or priority:low" "$p"

# The search is not vacuous for the page: a priority:high planted in a copy of docs/OPERATING.md is found.
mkdir -p "$TMP/planted/docs"
{ cat docs/OPERATING.md; echo '- **Order**: label the request priority:high.'; } >"$TMP/planted/docs/OPERATING.md"
planted=$(cd "$TMP/planted" && old_labels 2>/dev/null)
p=""
grep -qF 'docs/OPERATING.md' <<<"$planted" || p="the TC-038 search does not find a priority:high planted in docs/OPERATING.md"
expect "#133 TC-006 the TC-038 search covers docs/OPERATING.md: a planted priority:high in the page is found" "$p"

doc_problems() { # doc_problems <name> <text>: what the text lacks of the priority rules
  local name=$1 text=$2 s
  [ -n "$text" ] || { echo "$name: not found"; return; }
  for s in 'priority:must' 'priority:should' 'priority:could' 'priority:wont' 'sub-issue' 'in focus' 'conflicting priority labels' \
    'factory-hold' 'no priority' "priority won't" 'priority only applies to requests'; do
    grep -qF -- "$s" <<<"$text" || echo "$name does not mention \"$s\""
  done
  grep -qE 'must.*should.*could' <<<"$text" || echo "$name does not give the order must, should, could"
  grep -qiE 'only (on|to|for) requests|only applies to requests' <<<"$text" || echo "$name does not say that priority applies only to requests"
}
p=$(doc_problems 'the supervisor section of core/docs/WORKFLOW.md' "$(awk '/^## / {on = /Supervisor/} on' core/docs/WORKFLOW.md)")
expect "TC-039 the supervisor section of WORKFLOW.md describes the MoSCoW labels, the order, the focus and the summary reasons" "$p"

# #133: the owner's page docs/OPERATING.md tells the same rules in owner language (FR-QUEUEPRIO-019, UC-QUEUEPRIO-008).
OPS=$(cat docs/OPERATING.md 2>/dev/null)
page_lacks() { # page_lacks <literal>...: the literals the page does not contain
  local s
  [ -n "$OPS" ] || { echo "docs/OPERATING.md: not found"; return; }
  for s in "$@"; do grep -qF -- "$s" <<<"$OPS" || echo "docs/OPERATING.md does not mention \"$s\""; done
}
page_line() { # page_line <description> <ERE>...: no line of the page matches every pattern (case-insensitive)
  local what=$1 lines=$OPS re
  shift
  [ -n "$OPS" ] || { echo "docs/OPERATING.md: not found"; return; }
  for re in "$@"; do lines=$(grep -iE -- "$re" <<<"$lines"); done
  [ -n "$lines" ] || echo "docs/OPERATING.md does not say $what"
}

p=""
add page_lacks 'priority:must' 'priority:should' 'priority:could' 'priority:wont'
add page_line 'the order must, then should, then could' 'must.*should.*could'
expect "#133 TC-001 docs/OPERATING.md names the four labels priority:must|should|could|wont and the order must, should, could" "$p"

p=""
add page_line 'that priority is set only on requests' 'only (on|to) requests|only applies to requests'
add page_line 'that use cases inherit the priority of their request' 'inherit'
add page_lacks 'no priority'
expect "#133 TC-002 docs/OPERATING.md says priority is set only on requests, use cases inherit it, and a request with no priority launches nothing" "$p"

p=""
add page_lacks 'sub-issue list' 'in focus'
add page_line 'that the request keeps the focus while it has an issue in the factory' 'keeps[^.]*focus' 'in the factory'
expect "#133 TC-003 docs/OPERATING.md gives the tie-break by sub-issue list and the request in focus, which keeps it while it has an issue in the factory" "$p"

p=""
add page_lacks "priority won't" 'conflicting priority labels' 'factory-hold'
add page_line 'that a priority:wont request stays open' 'priority:wont' '(stays|remains) open'
add page_line 'that two or more priority labels launch nothing' 'two or more' 'launch' '\b(none|nothing|no|not)\b'
add page_line 'that factory-hold sets one use case aside' 'factory-hold' 'use case'
expect "#133 TC-004 docs/OPERATING.md explains wont (the request stays open), conflicting labels (two or more launch nothing) and factory-hold for one use case" "$p"

p=""
add page_lacks 'no priority' "priority won't" 'conflicting priority labels' 'priority only applies to requests'
expect "#133 TC-005 docs/OPERATING.md gives the four summary reasons by their literal text, with a straight apostrophe" "$p"

p=$(doc_problems docs/OPERATING.md "$OPS")
expect "#133 TC-007 docs/OPERATING.md passes the same doc check as the supervisor section of WORKFLOW.md" "$p"

# The older checks on the page (#93 TC-020 and TC-021 in tests/static.test.sh) keep holding once the Order bullet is replaced.
p=""
grep -F '/factory-request' <<<"$OPS" | grep -iE 'asks?[^.]*priority' | grep -qi 'label' ||
  p+="docs/OPERATING.md no longer says that /factory-request asks the request's priority and labels the request with it"$'\n'
grep -i 'doctor' <<<"$OPS" | grep -i 'install' | grep -qi 'priority' ||
  p+="docs/OPERATING.md no longer says that factory doctor and the installer create the priority labels"$'\n'
p+=$(grep -nE 'priority:(high|low)' <<<"$OPS")
expect "#133 TC-008 docs/OPERATING.md still passes the older checks: the /factory-request priority bullet stays, no priority:high or priority:low" "$p"

# The entry belongs to the first release after 0.11.2: the sections above "## 0.11.2" (Unreleased until it is released).
new=$(awk '/^## 0\.11\.2( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md)
p=""
[ -n "$new" ] || p+="CHANGELOG.md has no section above ## 0.11.2"$'\n'
grep -qiE 'moscow|priority:must' <<<"$new" || p+="the new CHANGELOG.md section does not mention the MoSCoW priority labels"$'\n'
{ grep -qF 'priority:high' <<<"$new" && grep -qF 'priority:low' <<<"$new"; } ||
  p+="the new CHANGELOG.md section does not mention the removal of priority:high/priority:low"$'\n'
expect "TC-040 CHANGELOG.md has an entry above 0.11.2 for the MoSCoW labels and the removal of priority:high/priority:low" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
