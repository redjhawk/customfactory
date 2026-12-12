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
# Every call is logged, one line, to $FAKE_FIX/calls; writes succeed and change nothing.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
fix=$FAKE_FIX
printf '%s\n' "$*" >>"$fix/calls"
case "$1 $2" in
  "run list") cat "$fix/runs.json"; exit 0 ;;
  "issue list")
    case " $* " in
      *" --label ai-dev "*) jq '[.[] | select(any(.labels[]; .name == "ai-dev")) | {number, labels}]' "$fix/open.json" ;;
      *" --label "*) echo '[]' ;;
      *) cat "$fix/open.json" ;;
    esac
    exit 0 ;;
  "issue view") jq --argjson n "$3" '([.[] | select(.number == $n) | {labels, state: "OPEN"}][0]) // {labels: [], state: "CLOSED"}' "$fix/open.json"; exit 0 ;;
  "issue comment"|"issue create") cat >/dev/null; exit 0 ;;
  "issue edit"|"issue close"|"label create") exit 0 ;;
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
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $FIX/out, exit code in $FIX/rc
  : >"$FIX/calls"
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    node "$ROOT/core/bin/supervisor.mjs" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
writes() { grep -E '^(issue (comment|edit|close|create)|label create)( |$)' "$FIX/calls"; }
launched() { sed -nE 's/^issue edit ([0-9]+) .*--add-label ai-dev.*/\1/p' "$FIX/calls" | tr '\n' ' ' | sed 's/ $//'; }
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
issues "$(iss 118 type:request,priority:could)" "$(iss 1181 type:use-case,ai-dev)" "$(iss 1182 type:use-case)" \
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
issues "$(iss 118 type:request,priority:must)" "$(iss 1181 type:use-case,ai-dev)" "$(iss 1182 type:use-case)" "$(iss 1183 type:use-case)"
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
issues "$(iss 118 type:request,priority:should)" "$(iss 1181 type:use-case,ai-dev)" "$(iss 1182 type:use-case)" \
  "$(iss 200 type:request)" "$(iss 2001 type:use-case)"
subs '{"118": [1181, 1182], "200": [2001]}'
running 1181
pass --dry-run
no_queue() {
  if grep -qE '^queue:.*order' "$FIX/out"; then echo "a queue order with no free place: $(grep -E '^queue:' "$FIX/out")"; fi
  if grep -qE "${TAB}(not launched|note)${TAB}" "$FIX/out"; then echo "exclusion lines with no free place:"; grep -E "${TAB}(not launched|note)${TAB}" "$FIX/out"; fi
}
p=""
add exit_ok
add no_queue
add no_writes
expect "TC-036 with no free place, --dry-run prints no queue and no exclusion lines, and writes nothing" "$p"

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

echo "documentation"
# docs/OPERATING.md is outside the paths the code stages may edit (FACTORY_CODE_PATHS), so these checks
# cover the files a stage can change; the OPERATING.md edit of FR-QUEUEPRIO-018 is made outside the code stages.
p=$(grep -rnE 'priority:(high|low)' core README.md skills templates)
expect "TC-038 core/, README.md, skills/ and templates/ no longer mention priority:high or priority:low" "$p"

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
