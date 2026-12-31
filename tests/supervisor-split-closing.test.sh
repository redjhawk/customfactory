#!/usr/bin/env bash
# The supervisor closes a split issue once its components are finished, whoever merged them (#290,
# docs/specifications/split-issue-closing): core/bin/supervisor.mjs run as a process (one pass per run, or the run's
# --close-split mode), in a temporary git repository, against a fake gh that serves a scripted GitHub state (issues,
# sub-issues, pull requests, comments, events), applies the writes to it and logs them, and a fake claude that passes
# the probe. Then the documentation checks. Offline: no GitHub, no Claude.
# shellcheck disable=SC2016 # the single-quoted $ are jq variables
set -uo pipefail
unset -v FACTORY_HOME GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY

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

# The fake gh. The GitHub state is $FAKE_FIX/state.json: {issues: {"<n>": {number, title, state (open|closed),
# state_reason, labels [names], milestone, created_at, subs [sub-issue numbers, in order], prs [{number, merged, oid}]
# (the pull requests linked as closing the issue), comments [{user: {login}, body, created_at}], events [{event,
# created_at}]}}, releases [{tag_name, draft, prerelease, published_at}], milestones [{number, title}], clock}. Writes
# change the state; their time is 2026-12-24T12:00:00Z plus the clock, in seconds, which each write advances. The
# factory runs are $FAKE_FIX/runs.json. Every call is logged to $FAKE_FIX/calls, every write call to $FAKE_FIX/writes.
# A call whose arguments contain a line of $FAKE_FIX/fail fails as GitHub would on a server error.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
fix=$FAKE_FIX
S=$fix/state.json
all="$*"
printf '%s\n' "$all" >>"$fix/calls"
if [ -s "$fix/fail" ]; then
  while IFS= read -r pat; do
    if [ -n "$pat" ] && [[ $all == *"$pat"* ]]; then echo "gh: HTTP 502: Bad Gateway (fake failure on '$pat')" >&2; exit 1; fi
  done <"$fix/fail"
fi
upd() { jq "$@" "$S" >"$S.tmp" && mv "$S.tmp" "$S"; }
wrote() { printf '%s\n' "$all" >>"$fix/writes"; }
NOW='(("2026-12-24T12:00:00Z" | fromdate) + .clock | todate)'
opt() { # opt <flag> <args>...: the value after the first <flag>
  local f=$1 prev="" a
  shift
  for a in "$@"; do if [ "$prev" = "$f" ]; then printf '%s' "$a"; return 0; fi; prev=$a; done
  return 1
}
comment_on() { upd --arg n "$1" --arg b "$2" ".clock += 1 | .issues[\$n].comments += [{user: {login: \"owner\"}, body: \$b, created_at: $NOW}]"; }
close_it() {
  upd --arg n "$1" ".clock += 1 | .issues[\$n].state = \"closed\" | .issues[\$n].state_reason = \"completed\"
    | .issues[\$n].events += [{event: \"closed\", created_at: $NOW}]"
}
ISSUE='{number, title, state, state_reason, milestone, created_at, labels: (.labels | map({name: .}))}'

case "$1 $2" in
  "run list") if [ -f "$fix/runs.json" ]; then cat "$fix/runs.json"; else echo '[]'; fi; exit 0 ;;
  "run view") echo '{"jobs": [{"name": "factory", "steps": [{"name": "run"}]}]}'; exit 0 ;;
  "repo view") echo '{"nameWithOwner": "o/r"}'; exit 0 ;;
  "issue list")
    label=$(opt --label "$@") || label=""
    state=$(opt --state "$@") || state=open
    jq --arg l "$label" --arg s "$state" '[.issues[] | select($s == "all" or .state == $s) | select($l == "" or (.labels | index($l)))
      | {number, title, body: "", state: (.state | ascii_upcase), labels: (.labels | map({name: .})), author: {login: "owner"},
         createdAt: .created_at}] | sort_by(.number) | reverse' "$S"
    exit 0 ;;
  "issue view")
    jq --arg n "$3" '.issues[$n] // {number: ($n | tonumber), title: "", state: "closed", milestone: null, labels: []}
      | {number, title, state: (.state | ascii_upcase), milestone, labels: (.labels | map({name: .}))}' "$S"
    exit 0 ;;
  "issue comment")
    wrote
    if f=$(opt --body-file "$@"); then
      if [ "$f" = - ]; then body=$(cat); else body=$(cat "$f"); fi
    elif body=$(opt --body "$@") || body=$(opt -b "$@"); then :
    else body=$(cat); fi
    comment_on "$3" "$body"
    echo "https://github.com/o/r/issues/$3#issuecomment-1"
    exit 0 ;;
  "issue close")
    wrote
    if c=$(opt --comment "$@") || c=$(opt -c "$@"); then comment_on "$3" "$c"; fi
    close_it "$3"
    exit 0 ;;
  "issue edit"|"issue reopen"|"issue create"|"label create"|"workflow run") wrote; cat >/dev/null; exit 0 ;;
  "pr view") echo '{"state": "OPEN"}'; exit 0 ;;
esac

if [ "$1" = api ]; then
  shift
  path="" method="" jqx="" fields=()
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift 2 ;;
      -f|-F|--field|--raw-field) fields+=("$2"); shift 2 ;;
      -q|--jq) jqx=$2; shift 2 ;;
      -H|--header|--input|-t|--template|--cache|--hostname) shift 2 ;;
      -*) shift ;;
      *) [ -n "$path" ] || path=$1; shift ;;
    esac
  done
  field() { local f; for f in ${fields[@]+"${fields[@]}"}; do if [ "${f%%=*}" = "$1" ]; then printf '%s' "${f#*=}"; return 0; fi; done; return 1; }
  if [ -z "$method" ]; then if [ ${#fields[@]} -gt 0 ]; then method=POST; else method=GET; fi; fi
  method=${method^^}
  p=${path%%\?*}
  q=""
  [[ $path != *\?* ]] || q=${path#*\?}
  page=$(grep -oE '(^|&)page=[0-9]+' <<<"$q" | grep -oE '[0-9]+$')
  later() { [ -n "$page" ] && [ "$page" -gt 1 ]; }
  out() { if [ -n "$jqx" ]; then jq -r "$jqx"; else cat; fi; }
  n=${p#repos/o/r/issues/}
  n=${n%%/*}
  case "$method $p" in
    *" graphql")
      num=$(field number) || { echo "fake gh: graphql without -F number=" >&2; exit 1; }
      jq --arg n "$num" '{data: {repository: {issue: {closedByPullRequestsReferences: {
        nodes: ((.issues[$n].prs // []) | map({number, merged, mergeCommit: (if .oid then {oid} else null end)})),
        pageInfo: {hasNextPage: false, endCursor: null}}}}}}' "$S" | out ;;
    "GET repos/o/r/issues/"*"/sub_issues")
      if later; then echo '[]'; else
        jq --arg n "$n" '. as $r | (.issues[$n].subs // []) | map($r.issues[tostring] | {number, title, state, state_reason, created_at})' "$S" | out
      fi ;;
    "GET repos/o/r/issues/"*"/comments")
      if later; then echo '[]'; else jq --arg n "$n" '.issues[$n].comments // []' "$S" | out; fi ;;
    "GET repos/o/r/issues/"*"/events")
      if later; then echo '[]'; else jq --arg n "$n" '.issues[$n].events // []' "$S" | out; fi ;;
    "GET repos/o/r/issues/"*"/parent")
      par=$(jq -r --argjson n "$n" 'first(.issues[] | select(.subs | index($n)) | .number) // empty' "$S")
      [ -n "$par" ] || { echo 'gh: Not Found (HTTP 404)' >&2; exit 1; }
      echo "{\"number\": $par}" | out ;;
    "GET repos/o/r/issues/"*"/dependencies/blocked_by") echo '[]' ;;
    "GET repos/o/r/issues/"*) jq --arg n "$n" ".issues[\$n] | $ISSUE" "$S" | out ;;
    "PATCH repos/o/r/issues/"*)
      wrote
      if s=$(field state) && [ "$s" = closed ]; then close_it "$n"; fi
      jq --arg n "$n" ".issues[\$n] | $ISSUE" "$S" | out ;;
    "GET repos/o/r/releases")
      if later; then echo '[]'; else jq '.releases' "$S" | out; fi ;;
    "GET repos/o/r/milestones")
      if later; then echo '[]'; else jq '.milestones | map(. + {state: "open"})' "$S" | out; fi ;;
    "POST repos/o/r/milestones") wrote; echo 'gh: Validation Failed (HTTP 422)' >&2; exit 1 ;;
    "GET repos/o/r/contents/"*) echo 'gh: Not Found (HTTP 404)' >&2; exit 1 ;;
    *) echo "fake gh: unexpected api $method $path" >&2; exit 1 ;;
  esac
  exit 0
fi
echo "fake gh: unexpected $all" >&2
exit 1
EOF
# The fake claude: the probe prints the nonce of .factory-probe, as on a working runner; the ranking agent fails.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
if [ -f .factory-probe ]; then cat .factory-probe; exit 0; fi
echo "fake claude: no ranking" >&2
exit 1
EOF
chmod +x "$BIN/gh" "$BIN/claude"

FIX=""
G() { git -C "$FIX/work" -c user.name=test -c user.email=test@example.com -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
commit() { G commit -q --allow-empty -m "$1" && G rev-parse HEAD; } # commit <message>: a commit on the current branch, its SHA
new_fixture() {
  FIX=$(mktemp -d "$TMP/fix.XXXXXX")
  git init -q -b main "$FIX/work"
  commit 'initial' >/dev/null
  echo '{"issues": {}, "releases": [], "milestones": [], "clock": 0}' >"$FIX/state.json"
  echo '[]' >"$FIX/runs.json"
  : >"$FIX/calls"
  : >"$FIX/writes"
  : >"$FIX/fail"
}
upd() { jq "$@" "$FIX/state.json" >"$FIX/s.tmp" && mv "$FIX/s.tmp" "$FIX/state.json"; }
OID=0123456789abcdef0123456789abcdef01234567
add_issue() { # add_issue <n> <open|completed|not_planned> <labels, comma-separated> <title> [parent] [created at]
  upd --argjson n "$1" --arg st "$2" --arg l "$3" --arg t "$4" --arg p "${5:-}" --arg at "${6:-2026-11-01T00:00:00Z}" '
    .issues[$n | tostring] = {number: $n, title: $t, state: (if $st == "open" then "open" else "closed" end),
      state_reason: (if $st == "open" then null else $st end), labels: ($l | split(",") | map(select(length > 0))),
      milestone: null, created_at: $at, subs: [], prs: [], comments: [], events: []}
    | if $p != "" then .issues[$p].subs += [$n] else . end'
}
SPLIT=type:use-case,factory:split
split() { add_issue "$1" open "${2:-$SPLIT}" "Change $1"; } # split <n> [labels]: an open split issue
pr() { upd --arg n "$1" --argjson pr "$2" --arg oid "${3:-$OID}" '.issues[$n].prs += [{number: $pr, merged: true, oid: $oid}]'; } # pr <issue> <pr> [sha]
unmerged_pr() { upd --arg n "$1" --argjson pr "$2" '.issues[$n].prs += [{number: $pr, merged: false, oid: null}]'; }
# comp <split issue> <n> <title> <open|completed|not_planned> [merged pull request] [created at]: a component sub-issue
comp() {
  add_issue "$2" "$4" type:technical "$3" "$1" "${6:-2026-11-01T00:00:00Z}"
  [ -z "${5:-}" ] || pr "$2" "$5"
}
merged() { comp "$1" "$2" "$3" completed "$4" "${5:-}"; } # merged <split issue> <n> <title> <pr> [created at]
# The owner, or GitHub after a merge, closes component #n with the merged pull request #pr.
merge_now() { upd --arg n "$1" '.issues[$n].state = "closed" | .issues[$n].state_reason = "completed"'; pr "$1" "$2"; }
say() { # say <n> <created at> <body>: a comment of the owner's token (the factory's), already on #n
  upd --arg n "$1" --arg at "$2" --arg b "$3" '.issues[$n].comments += [{user: {login: "owner"}, body: $b, created_at: $at}]'
}
event() { upd --arg n "$1" --arg e "$2" --arg at "$3" '.issues[$n].events += [{event: $e, created_at: $at}]'; } # event <n> <event> <at>
set_state() { upd --arg n "$1" --arg s "$2" '.issues[$n].state = $s'; }
reopen() { # the owner reopens #n
  upd --arg n "$1" '.clock += 1 | .issues[$n].state = "open" | .issues[$n].state_reason = "reopened"
    | .issues[$n].events += [{event: "reopened", created_at: (("2026-12-24T12:00:00Z" | fromdate) + .clock | todate)}]'
}
fail_on() { printf '%s\n' "$1" >>"$FIX/fail"; }
heal() { : >"$FIX/fail"; }
# A split closing comment as the factory posts it, listing these components.
split_comment() { # split_comment <first line> <component numbers, JSON array> <component lines>...
  local first=$1 list=$2
  shift 2
  printf '%s\n\n%s\n\n<!-- agent-factory -->\n<!-- factory-split-closed {"components":%s} -->\n' "$first" "$(printf '%s\n' "$@")" "$list"
}

ENV_UNSET=(-u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH
  -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN
  -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL -u FACTORY_SUPERVISOR)
supervisor() { # supervisor <args>...: the supervisor in the work directory; stdout in $FIX/out, stderr in $FIX/err, exit code in $FIX/rc
  : >"$FIX/calls"
  : >"$FIX/writes"
  local cmd=(node "$ROOT/core/bin/supervisor.mjs")
  [ -z "${VIA_FACTORY:-}" ] || cmd=(bash "$ROOT/core/bin/factory" supervise)
  (cd "$FIX/work" && env "${ENV_UNSET[@]}" \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-0}" \
    "${cmd[@]}" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}
pass() { supervisor "$@"; } # pass [--dry-run]: one supervisor pass (VIA_FACTORY=1: through factory supervise)
# run_close <split issue> <component> <pull request>: the closing of a factory run that merged <pull request> of
# <component>, as close_split_parent calls it.
run_close() { supervisor --close-split "$1" --component "$2" --pr "$3"; }

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
q() { jq -r "$@" "$FIX/state.json"; }
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
is_closed() { [ "$(q --arg n "$1" '.issues[$n].state')" = closed ] || echo "#$1 is still open"; }
is_open() { [ "$(q --arg n "$1" '.issues[$n].state')" = open ] || echo "#$1 was closed"; }
comment_count() { local c; c=$(q --arg n "$1" '.issues[$n].comments | length'); [ "$c" = "$2" ] || echo "#$1 has $c comments, expected $2"; }
no_comment() { comment_count "$1" 0; }
# The split closing comments on #n: those whose first visible line says that every component is merged or finished.
split_comment_count() {
  local c
  c=$(q --arg n "$1" '[.issues[$n].comments[].body | select(test("Every component of this change is"))] | length')
  [ "$c" = "$2" ] || echo "#$1 has $c split closing comments, expected $2"
}
last_body() { q --arg n "$1" '.issues[$n].comments[-1].body // ""'; }
# The visible lines of #n's last comment: no blank line, no HTML comment.
visible() { last_body "$1" | grep -vE '^\s*(<!--.*-->)?\s*$'; }
visible_is() { # visible_is <n> <lines, newline-separated>
  local v
  v=$(visible "$1")
  [ "$v" = "$2" ] || printf 'the last comment on #%s reads:\n%s\nexpected:\n%s\n' "$1" "${v:-(no comment)}" "$2"
}
# Outputs are read whole, never piped into grep -q: its early exit would kill the writer and pipefail fail the check (#230).
first_line_is() { local v; v=$(visible "$1"); [ "${v%%$'\n'*}" = "$2" ] || printf 'the last comment on #%s starts "%s", expected "%s"\n' "$1" "${v%%$'\n'*}" "$2"; }
has_comment_line() { local v; v=$(visible "$1"); grep -qxF -- "$2" <<<"$v" || printf 'the last comment on #%s has no line "%s":\n%s\n' "$1" "$2" "$(last_body "$1")"; }
lacks_text() { local b; b=$(last_body "$1"); ! grep -qF -- "$2" <<<"$b" || printf 'the last comment on #%s says "%s":\n%s\n' "$1" "$2" "$b"; }
summary_has() { grep -qxF -- "$1" "$FIX/out" || printf 'the summary has no line "%s":\n%s\n' "$1" "$(cat "$FIX/out")"; }
summary_matches() { grep -qxE -- "$1" "$FIX/out" || printf 'the summary has no line matching /%s/:\n%s\n' "$1" "$(cat "$FIX/out")"; }
no_split_line() { local l; l=$(grep -E "^#$1 split issue" "$FIX/out"); [ -z "$l" ] || printf 'split summary lines about #%s:\n%s\n' "$1" "$l"; }
no_writes() { [ ! -s "$FIX/writes" ] || printf 'write calls to GitHub:\n%s\n' "$(cat "$FIX/writes")"; }
writes_on() { # writes_on <n>...: the write calls that touch one of these issues
  local n
  for n in "$@"; do
    grep -E "^(issue (comment|close|edit|reopen) $n( |$))|(repos/o/r/issues/$n([/? ]|$))" "$FIX/writes" | sed "s/^/write call on #$n: /"
  done
}
split_lines() { grep -E '^#[0-9]+ split issue ' "$FIX/out" | sort; }

# The shared fixture: split issue #10 with components #11 "Core", #12 "Docs", #13 "Tools".
ALL_MERGED='Every component of this change is merged.'
THREE_LINES=$'#11 Core, merged in #21\n#12 Docs, merged in #22\n#13 Tools, merged in #23'
all_merged_fixture() { # #11, #12 merged by the factory, #13 merged by the owner by hand: all closed by merged pull requests
  new_fixture
  split 10 "${1:-$SPLIT}"
  merged 10 11 Core 21
  merged 10 12 Docs 22
  merged 10 13 Tools 23
}

echo "the last component merged by hand"
all_merged_fixture
pass
p=""
add exit_ok
add split_comment_count 10 1
add visible_is 10 "$ALL_MERGED"$'\n'"$THREE_LINES"
add is_closed 10
add summary_has '#10 split issue closed, 3 of 3 components merged'
expect "TC-001 three components merged, the last by hand: the next pass posts one comment listing #11, #12, #13 with their PRs, closes #10 and names it in the summary, with no release" "$p"

echo "the run that merges the last component"
run_fixture() { # #11, #12 merged; #13 open, its PR #23 being merged by the run (GitHub has not closed #13 yet)
  new_fixture
  split 10
  merged 10 11 Core 21
  merged 10 12 Docs 22
  comp 10 13 Tools open
}
run_fixture
run_close 10 13 23
p=""
add exit_ok
add split_comment_count 10 1
add visible_is 10 "$ALL_MERGED"$'\n'"$THREE_LINES"
add is_closed 10
expect "TC-003 the run that merges #23 closes #10 in that run, with the same comment as a pass, before GitHub has closed #13" "$p"

run_fixture
merge_now 13 23
run_close 10 13 23
p=""
add exit_ok
add split_comment_count 10 1
add visible_is 10 "$ALL_MERGED"$'\n'"$THREE_LINES"
add is_closed 10
expect "TC-003 the run that merges #23 closes #10 with the same comment once GitHub has closed #13" "$p"

p=""
body=$(awk '/^close_split_parent\(\) \{/ {on = 1} on {print} on && /^\}/ {exit}' core/bin/factory.sh)
[ -n "$body" ] || p+="core/bin/factory.sh has no function close_split_parent"$'\n'
grep -qF -- '--close-split' <<<"$body" || p+="close_split_parent does not call the supervisor's --close-split mode"$'\n'
grep -qF -- '--component' <<<"$body" || p+="close_split_parent does not pass the run's component (--component)"$'\n'
grep -qF -- '--pr' <<<"$body" || p+="close_split_parent does not pass the merged pull request (--pr)"$'\n'
! grep -qF 'the last one was' <<<"$body" || p+="close_split_parent still posts its own comment"$'\n'
expect "TC-003 close_split_parent in the run calls the supervisor's --close-split mode with the run's component and pull request" "$p"

echo "a component closed without a merge"
new_fixture
split 10
merged 10 11 Core 21
merged 10 12 Docs 22
comp 10 13 Tools not_planned
pass
p=""
add exit_ok
add first_line_is 10 'Every component of this change is finished; 2 of 3 merged.'
add has_comment_line 10 '#13 Tools, closed without a merge'
add lacks_text 10 "$ALL_MERGED"
add is_closed 10
add summary_has '#10 split issue closed, 2 of 3 components merged'
expect "TC-004 #11, #12 merged and #13 closed as not planned: #10 closes, its comment says 2 of 3 merged and lists #13 closed without a merge" "$p"

new_fixture
split 10
comp 10 11 Core not_planned
merged 10 12 Docs 22
comp 10 13 Tools open
run_close 10 13 23
p=""
add exit_ok
add first_line_is 10 'Every component of this change is finished; 2 of 3 merged.'
add lacks_text 10 "$ALL_MERGED"
add is_closed 10
expect "TC-005 the run merges #13 after #11 was closed as not planned: it closes #10, and the comment says 2 of 3 merged" "$p"

new_fixture
split 10
merged 10 11 Core 21
comp 10 12 Docs completed
unmerged_pr 12 22
comp 10 13 Tools completed
pass
p=""
add exit_ok
add first_line_is 10 'Every component of this change is finished; 1 of 3 merged.'
add has_comment_line 10 '#12 Docs, closed without a merge'
add has_comment_line 10 '#13 Tools, closed without a merge'
add is_closed 10
expect "TC-006 a component whose linked PR is closed unmerged and one closed by hand without a PR are finished, not merged: #10 closes with 1 of 3 merged" "$p"

echo "no component merged"
new_fixture
split 10
comp 10 11 Core not_planned
comp 10 12 Docs not_planned
p=""
for i in 1 2; do
  pass
  for o in "$(exit_ok)" "$(is_open 10)" "$(no_comment 10)" "$(writes_on 10)" \
    "$(summary_has '#10 split issue kept open, no component merged, waiting for the owner')"; do
    [ -z "$o" ] || p+="pass $i: $o"$'\n'
  done
done
expect "TC-007 both components closed as not planned: on two passes #10 stays open, gets no comment and no write, and the summary says it waits for the owner" "$p"

echo "an unfinished split issue"
new_fixture
split 10
merged 10 11 Core 21
comp 10 12 Docs open
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add writes_on 10
add no_split_line 10
expect "TC-008 #11 merged and #12 open: #10 is unchanged, with no comment, no write and no split summary line" "$p"

new_fixture
split 10
comp 10 11 Core not_planned
comp 10 12 Docs open
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add writes_on 10
add no_split_line 10
expect "TC-008 #11 closed without a merge and #12 open: #10 is unchanged, with no comment, no write and no split summary line" "$p"

echo "issues that are not open split issues"
new_fixture
publish_sha=$(G rev-parse HEAD)
G tag v1.0.0 "$publish_sha"
upd '.releases += [{tag_name: "v1.0.0", draft: false, prerelease: false, published_at: "2026-12-01T00:00:00Z"}]'
add_issue 40 open type:request 'Request 40'
add_issue 41 completed type:use-case 'Use case 41' 40
pr 41 51 "$(commit 'Merge pull request #51')" # merged after v1.0.0: the request waits for a release
add_issue 50 open type:use-case 'Use case 50'
add_issue 52 completed type:technical 'Task 52' 50
pr 52 62
add_issue 60 completed "$SPLIT" 'Change 60'
merged 60 61 Core 71
pass
p=""
add exit_ok
add writes_on 40 50 60
add no_split_line 40
add no_split_line 50
add no_split_line 60
add is_open 40
add is_open 50
expect "TC-009 a request and a use case whose sub-issues are all merged, and a closed split issue, get no write and no split summary line" "$p"

echo "a reopened split issue"
all_merged_fixture
pass
p=""
[ "$(q '.issues["10"].state')" = closed ] || p+="precondition: the first pass did not close #10"$'\n'
reopen 10
pass
add exit_ok
add is_open 10
add writes_on 10
add comment_count 10 1
add no_split_line 10
expect "TC-010 #10 reopened by the owner after the factory closed it, with no new sub-issue: it stays open, with no comment and no split summary line" "$p"
merged 10 14 Extra 24
pass
p=""
add exit_ok
add is_closed 10
add split_comment_count 10 2
add visible_is 10 "$ALL_MERGED"$'\n'"$THREE_LINES"$'\n''#14 Extra, merged in #24'
add summary_has '#10 split issue closed, 4 of 4 components merged'
expect "TC-010 a new sub-issue #14 merged by #24: the next pass closes #10 again with a new comment listing #11 to #14" "$p"

all_merged_fixture
say 10 2026-12-02T00:00:00Z "$(split_comment "$ALL_MERGED" '[11,12]' '#11 Core, merged in #21' '#12 Docs, merged in #22')"
event 10 closed 2026-12-02T00:00:01Z
event 10 reopened 2026-12-03T00:00:00Z
say 10 2026-12-04T00:00:00Z "$(split_comment "$ALL_MERGED" '[11,12,13]' "$THREE_LINES")"
event 10 closed 2026-12-04T00:00:01Z
event 10 reopened 2026-12-05T00:00:00Z
pass
p=""
add exit_ok
add is_open 10
add writes_on 10
add comment_count 10 2
add no_split_line 10
expect "TC-011 #10 reopened with an older split closing comment listing #11, #12 and a latest one listing #11 to #13: the latest decides, #10 stays open untouched" "$p"

all_merged_fixture
say 10 2026-12-02T00:00:00Z $'<!-- agent-factory -->\nEvery component of this change is merged; the last one was #13.'
event 10 closed 2026-12-02T00:00:01Z
event 10 reopened 2026-12-03T00:00:00Z
pass
p=""
add exit_ok
add is_open 10
add writes_on 10
add comment_count 10 1
add no_split_line 10
expect "TC-012 #10 closed by an earlier version (\"...; the last one was #13.\"), reopened, with #11 to #13 opened before that comment: it stays open, no comment" "$p"
merged 10 14 Extra 24 2026-12-10T00:00:00Z
pass
p=""
add exit_ok
add is_closed 10
add split_comment_count 10 2
add has_comment_line 10 '#14 Extra, merged in #24'
expect "TC-012 #14 opened after the earlier version's comment and merged: the next pass closes #10 with a new comment that lists #14" "$p"

echo "held and already stuck split issues"
all_merged_fixture "$SPLIT,factory-hold"
pass
p=""
add exit_ok
add is_closed 10
add first_line_is 10 "$ALL_MERGED"
expect "TC-013 a split issue labelled factory-hold with every component merged is closed with its comment" "$p"

all_merged_fixture
add_issue 30 open "$SPLIT" 'Change 30'
merged 30 31 Api 41
comp 30 32 Web not_planned
pass
p=""
add exit_ok
add is_closed 10
add is_closed 30
add split_comment_count 10 1
add split_comment_count 30 1
add summary_has '#10 split issue closed, 3 of 3 components merged'
add summary_has '#30 split issue closed, 1 of 2 components merged'
expect "TC-014 two split issues finished before the update, with no factory comment, are both closed on the first pass" "$p"

echo "unreadable information"
two_splits_fixture() { # #10 (#11 to #13) and #30 (#31 "Api" by #41, #32 "Web" by #42), all merged
  all_merged_fixture
  split 30
  merged 30 31 Api 41
  merged 30 32 Web 42
}
for source in 'the sub-issue list (with their state)=issues/10/sub_issues' 'the pull requests of #11=number=11' \
  "the split issue's comments=issues/10/comments" "the split issue's events=issues/10/events"; do
  what=${source%%=*}
  pat=${source#*=}
  two_splits_fixture
  if [ "$pat" = issues/10/events ]; then # an interrupted closing: the comment is posted, #10 was never closed after it
    say 10 2026-12-02T00:00:00Z "$(split_comment "$ALL_MERGED" '[11,12,13]' "$THREE_LINES")"
  fi
  before=$(q '.issues["10"].comments | length')
  fail_on "$pat"
  pass
  p=""
  add exit_ok
  add is_open 10
  add writes_on 10
  add summary_matches '#10 split issue not checked, .+'
  add is_closed 30
  add split_comment_count 30 1
  expect "TC-015 when $what cannot be read, #10 stays open with nothing written, the summary says why, and #30 is closed in the same pass" "$p"
  heal
  pass
  p=""
  add exit_ok
  add is_closed 10
  add split_comment_count 10 1
  add comment_count 10 $((before == 0 ? 1 : before))
  expect "TC-015 once $what can be read again, the next pass closes #10 with one split closing comment" "$p"
done

echo "an interrupted closing"
all_merged_fixture
fail_on 'issue close 10'
pass
p=""
add exit_ok
add is_open 10
add split_comment_count 10 1
add summary_matches '#10 split issue not closed, .+'
expect "TC-016 the comment is posted but closing #10 fails: #10 stays open with one comment, and the summary says it was not closed and why" "$p"
heal
pass
p=""
add exit_ok
add is_closed 10
add split_comment_count 10 1
add comment_count 10 1
add summary_has '#10 split issue closed, 3 of 3 components merged'
expect "TC-016 the next pass closes #10 without a second split closing comment" "$p"

all_merged_fixture
fail_on 'issue comment 10'
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add summary_matches '#10 split issue not closed, .+'
expect "TC-017 posting the comment on #10 fails: #10 stays open with no comment, and the summary says it was not closed and why" "$p"
heal
pass
p=""
add exit_ok
add is_closed 10
add split_comment_count 10 1
expect "TC-017 the next pass posts one comment and closes #10" "$p"

run_fixture
fail_on 'issue close 10'
run_close 10 13 23
p=""
add exit_ok
add is_open 10
add split_comment_count 10 1
expect "TC-018 the run posts its comment on #10 but closing fails: the run ends normally, #10 open with one comment" "$p"
heal
merge_now 13 23
pass
p=""
add exit_ok
add is_closed 10
add split_comment_count 10 1
add comment_count 10 1
expect "TC-018 the supervisor's next pass closes #10 without a second comment after the run's" "$p"

run_fixture
fail_on 'issue comment 10'
run_close 10 13 23
p=""
add exit_ok
add is_open 10
add no_comment 10
expect "TC-018 the run's posting fails: the run ends normally and #10 stays open with no comment" "$p"
heal
merge_now 13 23
pass
p=""
add exit_ok
add is_closed 10
add split_comment_count 10 1
expect "TC-018 the supervisor's next pass posts one comment and closes #10" "$p"

echo "an issue that waits for the split issue"
waiting_fixture() { # all_merged_fixture, and #20 stopped with waiting-issue on #10
  all_merged_fixture
  add_issue 20 open type:use-case,factory:waiting 'Use case 20'
  say 20 2026-11-01T00:00:00Z $'<!-- agent-factory -->\n<!-- factory-stop {"reason":"waiting-issue","stage":"implement","round":1,"waiting_on":10} -->\nThe run stopped.'
}
relaunched() { # relaunched <n>: the last pass posted the supervisor's relaunch comment on #n
  local b
  b=$(last_body "$1")
  grep -qE "^issue comment $1( |$)" "$FIX/writes" && grep -qF '"action":"relaunch"' <<<"$b" ||
    printf '#%s was not resumed; the summary:\n%s\n' "$1" "$(cat "$FIX/out")"
}
not_relaunched() { ! grep -qE "^issue comment $1( |$)" "$FIX/writes" || printf 'write calls on #%s:\n%s\n' "$1" "$(cat "$FIX/writes")"; }
line_has() { local l; l=$(grep -E "^#$1${TAB}" "$FIX/out"); grep -qF -- "$2" <<<"$l" || printf 'no line of #%s with "%s"; the summary:\n%s\n' "$1" "$2" "$(cat "$FIX/out")"; }
waiting_fixture
MAX=1 pass
p=""
[ "$(q '.issues["10"].state')" = closed ] || p+="precondition: the first pass did not close #10"$'\n'
MAX=1 pass
add exit_ok
add relaunched 20
expect "TC-019 #20 stopped with waiting-issue on #10: once a pass closes #10, the next pass resumes #20 into the free place, with no owner action" "$p"

waiting_fixture
add_issue 21 open type:use-case,factory:implement 'Use case 21'
jq -n '[{databaseId: 1, displayTitle: "factory #21", status: "in_progress", conclusion: null,
  createdAt: "2026-12-24T00:00:00Z", updatedAt: "2026-12-24T00:00:00Z"}]' >"$FIX/runs.json"
MAX=1 pass
p=""
[ "$(q '.issues["10"].state')" = closed ] || p+="precondition: the first pass did not close #10"$'\n'
MAX=1 pass
add exit_ok
add not_relaunched 20
add line_has 20 'waiting for a place'
expect "TC-019 with #21 running and no free place, #20 is not resumed once #10 is closed: it waits for a place" "$p"

echo "the dry run"
dry_fixture() { # #10 finished, #30 kept open (none merged), #40 unreadable
  all_merged_fixture
  split 30
  comp 30 31 Api not_planned
  comp 30 32 Web not_planned
  split 40
  merged 40 41 Cli 51
  merged 40 42 Ui 52
  fail_on 'issues/40/sub_issues'
}
dry_fixture
VIA_FACTORY=1 pass --dry-run
p=""
add exit_ok
add summary_has '#10 split issue closed, 3 of 3 components merged'
add summary_has '#30 split issue kept open, no component merged, waiting for the owner'
add summary_matches '#40 split issue not checked, .+'
add no_writes
add is_open 10
add no_comment 10
expect "TC-020 factory supervise --dry-run prints the closed, kept-open and not-checked lines, and posts and closes nothing" "$p"
dry=$(split_lines)
pass
p=""
add exit_ok
real=$(split_lines)
[ -n "$real" ] && [ "$real" = "$dry" ] || p+="the real pass printed:"$'\n'"${real:-(nothing)}"$'\n'"the dry run printed:"$'\n'"${dry:-(nothing)}"$'\n'
expect "TC-020 a real pass on the same state prints the same split lines as the dry run" "$p"

echo "documentation"
section() { awk -v h="$2" '$0 == h {on = 1; next} on && /^## / {exit} on' "$1"; }
sentences() { sed 's/\([.;]\) /\1\n/g'; }
# has_sentence <text> <message> <pattern>...: a sentence of the text matches every pattern (grep -iE), else the message
has_sentence() {
  local text=$1 msg=$2 s
  shift 2
  s=$(sentences <<<"$text")
  local pat
  for pat in "$@"; do s=$(grep -iE -- "$pat" <<<"$s"); done
  [ -n "$s" ] || printf '%s\n' "$msg"
}

WHAT=$(section docs/MONOREPOS.md '## What a change does')
p=""
[ -n "$WHAT" ] || p+="docs/MONOREPOS.md has no section What a change does"$'\n'
add has_sentence "$WHAT" "no sentence says the split issue closes once every component is finished and at least one merged" \
  'split issue' 'clos' 'finished' 'at least one' 'merged'
add has_sentence "$WHAT" "no sentence says it closes also when the owner merged the last component by hand" 'clos' 'by hand'
add has_sentence "$WHAT" "no sentence says a component closed without a merge counts as finished and is listed as such" \
  'closed without a merge' 'finished|listed'
add has_sentence "$WHAT" "no sentence says that with no component merged the split issue stays open and waits for the owner" \
  'no component|none' 'merged' 'open' 'owner'
add has_sentence "$WHAT" "no sentence says a reopened split issue stays open until it has a new sub-issue and all are finished again" \
  'reopen' 'open' 'new' 'sub-issue'
expect "TC-023 docs/MONOREPOS.md, What a change does: the split issue closes once all components are finished and one merged, also by hand; none merged waits; reopened stays open" "$p"

OPS=$(awk 1 docs/OPERATING.md)
p=""
add has_sentence "$OPS" "no sentence says the owner need not close the split issue after merging the last component by hand" \
  'split issue' 'by hand' 'clos' "(do not|don't|need not|no need|by itself|itself|on its own|not have to|never)"
for line in '#<n> split issue closed, <k> of <m> components merged' '#<n> split issue kept open, no component merged, waiting for the owner' \
  '#<n> split issue not checked, <reason>' '#<n> split issue not closed, <reason>'; do
  grep -qF -- "$line" <<<"$OPS" || p+="docs/OPERATING.md does not give the summary line: $line"$'\n'
done
add has_sentence "$OPS" "no sentence says to close the split issue by hand when the change is abandoned" 'abandon' 'clos' 'by hand'
add has_sentence "$OPS" "no sentence says to reopen or add a component sub-issue to build it" 'reopen' 'add' 'component sub-issue'
expect "TC-024 docs/OPERATING.md: no need to close the split issue after a hand merge, the four summary lines, and what to do about waiting for the owner" "$p"

SUP=$(section core/docs/WORKFLOW.md '## Supervisor and repair')
p=""
[ -n "$SUP" ] || p+="core/docs/WORKFLOW.md has no section Supervisor and repair"$'\n'
add has_sentence "$SUP" "no sentence says the supervisor closes a split issue whose components are all finished and at least one merged" \
  'split issue' 'clos' 'finished' 'at least one' 'merged'
add has_sentence "$SUP" "no sentence says a reopened split issue with no new sub-issue stays open" 'split issue' 'reopen' 'sub-issue' 'open'
add has_sentence "$SUP" "no sentence says a split issue with no component merged stays open" 'split issue|component' 'no component|none' 'merged' 'open'
expect "TC-025 core/docs/WORKFLOW.md, Supervisor and repair: the supervisor's rule for closing split issues" "$p"

p=""
entries=$(grep -E '^- \*\*Split issue\*\*' docs/GLOSSARY.md)
count=$(grep -c . <<<"$entries")
[ -n "$entries" ] && [ "$count" = 1 ] || p+="docs/GLOSSARY.md has ${count:-0} entries **Split issue**, expected 1"$'\n'
grep -qF 'factory:split' <<<"$entries" || p+="the entry does not name the label factory:split"$'\n'
grep -qiE 'sub-issue per component|per component' <<<"$entries" || p+="the entry does not say one sub-issue per component"$'\n'
grep -qiE 'request' <<<"$entries" && grep -qiE 'use case' <<<"$entries" && grep -qiE 'not split issues' <<<"$entries" ||
  p+="the entry does not say requests and use cases are not split issues"$'\n'
expect "TC-026 docs/GLOSSARY.md has one entry Split issue: label factory:split, one sub-issue per component, requests and use cases are not split issues" "$p"

ENTRY='A split issue closes once its components are finished, also when the owner merged the last one by hand.'
p=""
# The fragment until the daily release, CHANGELOG.md after it: both are read together.
# Read whole, never piped into grep -q: its early exit would kill the writer and pipefail fail the check (#230).
changelog=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qxF -- "- $ENTRY" <<<"$changelog" || p+="neither CHANGELOG.md nor a changelog.d/ fragment has the entry: - $ENTRY"$'\n'
add has_sentence "$changelog" "no note says that split issues already stuck close on the first supervisor pass after the update" \
  'split issue' 'stuck|already' 'first' 'pass'
for f in changelog.d/*.md; do
  if [ "$f" = changelog.d/README.md ] || ! grep -qF -- "$ENTRY" "$f"; then continue; fi
  notes=$(awk '/^### / {on = ($0 == "### Optional notes")} on' "$f")
  add has_sentence "$notes" "$f has no note under ### Optional notes saying split issues already stuck close on the first pass" \
    'split issue' 'stuck|already' 'first'
  o=$(bash tools/release.sh check "$f" 2>&1) || p+="$f does not pass tools/release.sh check: $o"$'\n'
done
expect "TC-027 the changelog has the fix entry for split issues and, under Optional notes, says those already stuck close on the first pass" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
