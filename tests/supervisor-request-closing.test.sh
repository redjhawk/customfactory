#!/usr/bin/env bash
# The supervisor closes a finished request in the release that contains its work (#182,
# docs/specifications/request-closing): core/bin/supervisor.mjs run as a process, one pass per run, in a real temporary
# git repository with real tags and merge commits, against a fake gh that serves a scripted GitHub state, applies the
# writes to it and logs them. Then the documentation checks. Offline: no GitHub, no Claude.
set -uo pipefail
unset -v FACTORY_HOME GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY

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

# The fake gh. The GitHub state is $FAKE_FIX/state.json: {issues: {"<n>": {number, title, state (open|closed),
# state_reason, labels [names], milestone ({number, title} or null), subs [sub-issue numbers, in order],
# prs [{number, merged, oid}] (the pull requests linked as closing the issue), comments [{user: {login}, body,
# created_at}], events [{event, created_at}]}}, releases [{tag_name, draft, prerelease, published_at}],
# milestones [{number, title}], clock}. Writes change the state; their time is 2026-12-24T12:00:00Z plus the clock, in
# seconds, which each write advances; when $FAKE_FIX/same-second exists, a close does not advance it, so it shares the
# second of the comment written just before (as on GitHub, whose times go down to the second). Every call is logged to
# $FAKE_FIX/calls, every write call to $FAKE_FIX/writes.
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
  local tick=1
  [ ! -e "$fix/same-second" ] || tick=0
  upd --arg n "$1" --argjson tick "$tick" ".clock += \$tick | .issues[\$n].state = \"closed\" | .issues[\$n].state_reason = \"completed\"
    | .issues[\$n].events += [{event: \"closed\", created_at: $NOW}]"
}
ISSUE='{number, title, state, state_reason, milestone, labels: (.labels | map({name: .}))}'

case "$1 $2" in
  "run list") echo '[]'; exit 0 ;;
  "repo view") echo '{"nameWithOwner": "o/r"}'; exit 0 ;;
  "issue list")
    label=$(opt --label "$@") || label=""
    state=$(opt --state "$@") || state=open
    jq --arg l "$label" --arg s "$state" '[.issues[] | select($s == "all" or .state == $s) | select($l == "" or (.labels | index($l)))
      | {number, title, body: "", state: (.state | ascii_upcase), labels: (.labels | map({name: .})), author: {login: "owner"},
         createdAt: "2026-11-01T00:00:00Z"}] | sort_by(.number) | reverse' "$S"
    exit 0 ;;
  "issue view")
    jq --arg n "$3" '.issues[$n] | {number, title, state: (.state | ascii_upcase), milestone, labels: (.labels | map({name: .}))}' "$S"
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
  "issue edit")
    wrote
    if t=$(opt --milestone "$@") || t=$(opt -m "$@"); then
      jq -e --arg t "$t" 'any(.milestones[]; .title == $t)' "$S" >/dev/null || { echo "could not add to milestone '$t': '$t' not found" >&2; exit 1; }
      upd --arg n "$3" --arg t "$t" '.issues[$n].milestone = first(.milestones[] | select(.title == $t))'
    fi
    exit 0 ;;
  "issue reopen"|"issue create"|"label create"|"workflow run") wrote; cat >/dev/null; exit 0 ;;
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
        jq --arg n "$n" '. as $r | (.issues[$n].subs // []) | map($r.issues[tostring] | {number, title, state, state_reason})' "$S" | out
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
      if m=$(field milestone); then
        jq -e --argjson m "$m" 'any(.milestones[]; .number == $m)' "$S" >/dev/null || { echo 'gh: Validation Failed (HTTP 422)' >&2; exit 1; }
        upd --arg n "$n" --argjson m "$m" '.issues[$n].milestone = first(.milestones[] | select(.number == $m))'
      fi
      if s=$(field state) && [ "$s" = closed ]; then close_it "$n"; fi
      jq --arg n "$n" ".issues[\$n] | $ISSUE" "$S" | out ;;
    "GET repos/o/r/releases")
      if later; then echo '[]'; else jq '.releases' "$S" | out; fi ;;
    "GET repos/o/r/milestones")
      if later; then echo '[]'; else jq '.milestones | map(. + {state: "open"})' "$S" | out; fi ;;
    "GET repos/o/r/milestones/"*)
      jq --argjson m "${p##*/}" 'first(.milestones[] | select(.number == $m))' "$S" | out ;;
    "POST repos/o/r/milestones")
      wrote
      t=$(field title) || { echo 'gh: Validation Failed (HTTP 422): title missing' >&2; exit 1; }
      if jq -e --arg t "$t" 'any(.milestones[]; .title == $t)' "$S" >/dev/null; then
        echo 'gh: Validation Failed (HTTP 422): already_exists' >&2; exit 1
      fi
      upd --arg t "$t" '.milestones += [{number: (.milestones | length + 1), title: $t}]'
      jq '.milestones[-1] + {state: "open"}' "$S" | out ;;
    *) echo "fake gh: unexpected api $method $path" >&2; exit 1 ;;
  esac
  exit 0
fi
echo "fake gh: unexpected $all" >&2
exit 1
EOF
# No agent runs in these passes (FACTORY_MAX_ACTIVE=0, nothing to relaunch): a claude call fails loudly.
printf '#!/usr/bin/env bash\necho "fake claude: unexpected call" >&2\nexit 1\n' >"$BIN/claude"
chmod +x "$BIN/gh" "$BIN/claude"

FIX=""
G() { git -C "$FIX/work" -c user.name=test -c user.email=test@example.com -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
commit() { G commit -q --allow-empty -m "$1" && G rev-parse HEAD; } # commit <message>: a commit on the current branch, its SHA
new_fixture() {
  FIX=$(mktemp -d "$TMP/fix.XXXXXX")
  git init -q -b main "$FIX/work"
  commit 'initial' >/dev/null
  echo '{"issues": {}, "releases": [], "milestones": [], "clock": 0}' >"$FIX/state.json"
  : >"$FIX/calls"
  : >"$FIX/writes"
  : >"$FIX/fail"
}
upd() { jq "$@" "$FIX/state.json" >"$FIX/s.tmp" && mv "$FIX/s.tmp" "$FIX/state.json"; }
add_issue() { # add_issue <n> <open|completed|not_planned> <labels, comma-separated> <title> [parent]
  upd --argjson n "$1" --arg st "$2" --arg l "$3" --arg t "$4" --arg p "${5:-}" '
    .issues[$n | tostring] = {number: $n, title: $t, state: (if $st == "open" then "open" else "closed" end),
      state_reason: (if $st == "open" then null else $st end), labels: ($l | split(",") | map(select(length > 0))),
      milestone: null, subs: [], prs: [], comments: [], events: []}
    | if $p != "" then .issues[$p].subs += [$n] else . end'
}
request() { add_issue "$1" open "${2:-type:request}" "Request $1"; } # request <n> [labels]
use_case() { add_issue "$2" "$4" type:use-case "$3" "$1"; }       # use_case <request> <n> <title> <state>
task() { add_issue "$2" "$4" type:technical "$3" "$1"; }           # task <use case> <n> <title> <state>
pr() { upd --arg n "$1" --argjson pr "$2" --arg oid "$3" '.issues[$n].prs += [{number: $pr, merged: true, oid: $oid}]'; } # pr <issue> <pr> <sha>
publish() { # publish <tag> <sha> <published at> [published|draft|prerelease|none]: a git tag, and its GitHub release unless none
  local kind=${4:-published}
  G tag "$1" "$2"
  [ "$kind" = none ] && return
  upd --arg t "$1" --arg at "$3" --arg k "$kind" \
    '.releases += [{tag_name: $t, draft: ($k == "draft"), prerelease: ($k == "prerelease"), published_at: (if $k == "draft" then null else $at end)}]'
}
milestone() { upd --arg t "$1" '.milestones += [{number: (.milestones | length + 1), title: $t}]'; }
reopen() { # the owner reopens #n
  upd --arg n "$1" '.clock += 1 | .issues[$n].state = "open" | .issues[$n].state_reason = "reopened"
    | .issues[$n].events += [{event: "reopened", created_at: (("2026-12-24T12:00:00Z" | fromdate) + .clock | todate)}]'
}
close_now() { upd --arg n "$1" '.issues[$n].state = "closed" | .issues[$n].state_reason = "completed"'; } # closed by hand, before the pass
fail_on() { printf '%s\n' "$1" >>"$FIX/fail"; }
heal() { : >"$FIX/fail"; }

pass() { # pass [--dry-run]: one supervisor pass (VIA_FACTORY=1: through factory supervise); stdout in $FIX/out, exit code in $FIX/rc
  : >"$FIX/calls"
  : >"$FIX/writes"
  local cmd=(node "$ROOT/core/bin/supervisor.mjs")
  [ -z "${VIA_FACTORY:-}" ] || cmd=(bash "$ROOT/core/bin/factory" supervise)
  (cd "$FIX/work" && env -u GITHUB_STEP_SUMMARY -u GITHUB_RUN_ID -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH \
    -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    -u FACTORY_SMALL_LABEL -u FACTORY_TICKETS_LABEL \
    PATH="$BIN:$PATH" FAKE_FIX="$FIX" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE=0 \
    "${cmd[@]}" "$@" >"$FIX/out" 2>"$FIX/err")
  echo $? >"$FIX/rc"
}

# Checks: each prints what is wrong, nothing when it holds. add appends a check's report to p.
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }
q() { jq -r "$@" "$FIX/state.json"; }
exit_ok() { [ "$(cat "$FIX/rc")" = 0 ] || { echo "the supervisor exited with $(cat "$FIX/rc"):"; tail -5 "$FIX/err"; }; }
is_closed() { [ "$(q --arg n "$1" '.issues[$n].state')" = closed ] || echo "#$1 is still open"; }
is_open() { [ "$(q --arg n "$1" '.issues[$n].state')" = open ] || echo "#$1 was closed"; }
milestone_is() { # milestone_is <n> <title, or empty for none>
  local m
  m=$(q --arg n "$1" '.issues[$n].milestone.title // ""')
  [ "$m" = "$2" ] || echo "#$1 has the milestone '${m:-(none)}', expected '${2:-(none)}'"
}
milestones_titled() { # milestones_titled <title> <count>
  local c
  c=$(q --arg t "$1" '[.milestones[] | select(.title == $t)] | length')
  [ "$c" = "$2" ] || echo "the repository has $c milestones titled '$1', expected $2"
}
no_milestones() { local m; m=$(q '[.milestones[].title] | join(", ")'); [ -z "$m" ] || echo "milestones were created: $m"; }
# The first visible line of each comment on #n (HTML comments and blank lines skipped), one per line.
heads() { q --arg n "$1" '.issues[$n].comments[].body | split("\n") | map(select(test("^\\s*(<!--.*-->)?\\s*$") | not)) | .[0] // ""'; }
heads_are() { # heads_are <n> <first line of each comment, newline-separated>
  local h
  h=$(heads "$1")
  [ "$h" = "$2" ] || printf 'the comments on #%s start with:\n%s\nexpected:\n%s\n' "$1" "${h:-(no comment)}" "${2:-(no comment)}"
}
comment_count() { local c; c=$(q --arg n "$1" '.issues[$n].comments | length'); [ "$c" = "$2" ] || echo "#$1 has $c comments, expected $2"; }
no_comment() { comment_count "$1" 0; }
last_body() { q --arg n "$1" '.issues[$n].comments[-1].body // ""'; }
lists() { # lists <n> <descendant text> <pull request, or "closed without a pull request">: a line of #n's last comment has both
  local line
  line=$(last_body "$1" | grep -F -- "$2")
  if [ "${3#\#}" != "$3" ]; then
    grep -qE -- "$3([^0-9]|$)" <<<"$line" || printf 'the last comment on #%s has no line with "%s" and %s:\n%s\n' "$1" "$2" "$3" "$(last_body "$1")"
  else
    grep -qF -- "$3" <<<"$line" || printf 'the last comment on #%s has no line with "%s" and "%s":\n%s\n' "$1" "$2" "$3" "$(last_body "$1")"
  fi
}
says_no_release() { last_body "$1" | grep -qi 'no release names' || printf 'the last comment on #%s does not say that no release names it:\n%s\n' "$1" "$(last_body "$1")"; }
summary_has() { grep -qxF -- "$1" "$FIX/out" || printf 'the summary has no line "%s":\n%s\n' "$1" "$(cat "$FIX/out")"; }
no_summary_of() { local l; l=$(grep -E "^#$1([^0-9]|$)" "$FIX/out"); [ -z "$l" ] || printf 'summary lines about #%s:\n%s\n' "$1" "$l"; }
no_writes() { [ ! -s "$FIX/writes" ] || printf 'write calls to GitHub:\n%s\n' "$(cat "$FIX/writes")"; }
writes_on() { # writes_on <n>...: the write calls that touch one of these issues
  local n
  for n in "$@"; do
    grep -E "^(issue (comment|close|edit|reopen) $n( |$))|(repos/o/r/issues/$n([/? ]|$))" "$FIX/writes" | sed "s/^/write call on #$n: /"
  done
}
closing_lines() { grep -E '^#[0-9]+ (closed, |finished, )' "$FIX/out" | sort; }

# The shared fixture: request #10 with use cases #11 "A" (PR #21) and #12 "B" (PR #22), both closed; their merge commits
# are in v1.3.0 (published 2026-12-01) and v1.3.1 (published 2026-12-10).
released_fixture() {
  new_fixture
  request 10
  use_case 10 11 A completed
  use_case 10 12 B completed
  local a b
  a=$(commit 'Merge pull request #21')
  b=$(commit 'Merge pull request #22')
  pr 11 21 "$a"
  pr 12 22 "$b"
  publish v1.3.0 "$b" 2026-12-01T00:00:00Z
  publish v1.3.1 "$(commit 'later work')" 2026-12-10T00:00:00Z
}

echo "a finished request closes in its release"
released_fixture
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add lists 10 '#11 A' '#21'
add lists 10 '#12 B' '#22'
add milestone_is 10 v1.3.0
add summary_has '#10 closed, released in v1.3.0'
expect "TC-001 a request whose use cases are merged in v1.3.0 and v1.3.1 is closed in v1.3.0, with one comment listing A and B with their PRs, the milestone v1.3.0 and a summary line" "$p"

released_fixture
milestone v1.3.0
pass
p=""
add exit_ok
add milestone_is 10 v1.3.0
add milestones_titled v1.3.0 1
expect "TC-002 a milestone v1.3.0 that exists already is reused: #10 gets it and the repository still has one v1.3.0" "$p"

released_fixture
pass
p=""
add exit_ok
add milestones_titled v1.3.0 1
expect "TC-002 a missing milestone v1.3.0 is created exactly once" "$p"

new_fixture
request 10
use_case 10 11 A completed
task 11 13 T completed
c21=$(commit 'Merge pull request #21')
c24=$(commit 'Merge pull request #24')
c23=$(commit 'Merge pull request #23')
pr 11 21 "$c21"
pr 11 24 "$c24"
pr 13 23 "$c23"
publish v1.3.0 "$c23" 2026-12-01T00:00:00Z
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add lists 10 '#11 A' '#21'
add lists 10 '#11 A' '#24'
add lists 10 '#13 T' '#23'
add milestone_is 10 v1.3.0
expect "TC-003 a technical task under a use case is a descendant: the comment lists #11 with #21 and #24, and #13 with #23, and #10 closes in v1.3.0" "$p"

echo "an unfinished request stays open"
unfinished_fixture() { # unfinished_fixture <open descendant: 13 (task under #11) or 12 (use case)>
  new_fixture
  request 10
  use_case 10 11 A completed
  local a
  a=$(commit 'Merge pull request #21')
  pr 11 21 "$a"
  publish v1.3.0 "$a" 2026-12-01T00:00:00Z
  if [ "$1" = 13 ]; then task 11 13 T open; else use_case 10 12 B open; fi
}
unfinished_fixture 13
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add milestone_is 10 ''
add no_summary_of 10
expect "TC-004 a request whose technical task #13 under the merged use case is still open stays open, untouched, with no summary line" "$p"

unfinished_fixture 12
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add milestone_is 10 ''
add no_summary_of 10
expect "TC-004 a request with an open use case stays open, untouched, with no summary line" "$p"

new_fixture
request 10
publish v1.3.0 "$(commit 'work')" 2026-12-01T00:00:00Z
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add milestone_is 10 ''
add no_summary_of 10
expect "TC-005 a request with no sub-issue stays open, untouched, with no summary line, when releases are published" "$p"

new_fixture
request 10
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add milestone_is 10 ''
add no_summary_of 10
expect "TC-005 a request with no sub-issue stays open, untouched, in a repository without any tag" "$p"

echo "not planned and no pull request"
not_planned_fixture() {
  new_fixture
  request 10
  use_case 10 11 A completed
  use_case 10 12 B not_planned
  local a
  a=$(commit 'Merge pull request #21')
  pr 11 21 "$a"
  publish v1.3.0 "$a" 2026-12-01T00:00:00Z
}
not_planned_fixture
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add lists 10 '#12 B' 'closed without a pull request'
add milestone_is 10 v1.3.0
expect "TC-006 a use case closed as not planned without a PR counts as closed and adds no constraint: #10 closes in v1.3.0, #12 B listed as closed without a pull request" "$p"

echo "waiting for a release"
waiting_fixture() { # #11 merged in v1.3.0, #12 merged after it: in no tag
  new_fixture
  request 10
  use_case 10 11 A completed
  use_case 10 12 B completed
  local a b
  a=$(commit 'Merge pull request #21')
  publish v1.3.0 "$a" 2026-12-01T00:00:00Z
  b=$(commit 'Merge pull request #22')
  pr 11 21 "$a"
  pr 12 22 "$b"
}
waiting_fixture
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add milestone_is 10 ''
add summary_has '#10 finished, waiting for a release'
pass
add exit_ok
add is_open 10
add no_comment 10
add no_writes
add summary_has '#10 finished, waiting for a release'
expect "TC-008 a request whose #12 is merged after the latest release stays open with nothing posted, on two passes, and the summary says it waits for a release" "$p"

waiting_fixture
pass
publish v1.3.1 "$(G rev-parse HEAD)" 2026-12-10T00:00:00Z
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.1'
add milestone_is 10 v1.3.1
add summary_has '#10 closed, released in v1.3.1'
expect "TC-009 once v1.3.1 containing #12's merge is published, the next pass closes #10 in v1.3.1, not v1.3.0" "$p"

echo "which releases count"
release_kinds_fixture() { # release_kinds_fixture <kind of v1.3.0>: the work is in v1.3.0 and in v1.3.1 (published)
  new_fixture
  request 10
  use_case 10 11 A completed
  local a
  a=$(commit 'Merge pull request #21')
  pr 11 21 "$a"
  publish v1.3.0 "$a" 2026-12-01T00:00:00Z "$1"
  publish v1.3.1 "$(commit 'later work')" 2026-12-10T00:00:00Z
}
release_kinds_fixture draft
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.1'
add milestone_is 10 v1.3.1
expect "TC-010 a draft release v1.3.0 is ignored: #10 closes in v1.3.1" "$p"

release_kinds_fixture prerelease
pass
p=""
add exit_ok
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
expect "TC-010 a published prerelease v1.3.0 counts and is chosen as the earliest" "$p"

release_kinds_fixture none
pass
p=""
add exit_ok
add heads_are 10 'Released in v1.3.1'
add milestone_is 10 v1.3.1
expect "TC-010 a tag v1.3.0 without any GitHub release is ignored: #10 closes in v1.3.1" "$p"

echo "containment is git ancestry"
# #21's merge commit is on a side branch, dated after the tag, and reaches v1.3.0 only through a later merge.
ancestry_fixture() { # ancestry_fixture <with #22 merged after the tag: yes|no>
  new_fixture
  request 10
  use_case 10 11 A completed
  local x m
  G checkout -q -b side
  x=$(GIT_COMMITTER_DATE=2027-01-15T00:00:00Z GIT_AUTHOR_DATE=2027-01-15T00:00:00Z commit 'Merge pull request #21')
  G checkout -q main
  commit 'other work' >/dev/null
  G merge -q --no-ff --no-edit -m 'Merge branch side' side
  m=$(G rev-parse HEAD)
  publish v1.3.0 "$m" 2026-12-01T00:00:00Z
  pr 11 21 "$x"
  if [ "$1" = yes ]; then
    use_case 10 12 B completed
    pr 12 22 "$(commit 'Merge pull request #22')"
  fi
}
ancestry_fixture no
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
expect "TC-012 a merge commit that reaches the tag only through a later merge, and is dated after it, is contained in v1.3.0" "$p"

ancestry_fixture yes
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add summary_has '#10 finished, waiting for a release'
expect "TC-012 with another PR merged but not an ancestor of the tag, the request waits" "$p"

echo "no release"
new_fixture
request 10
use_case 10 11 A completed
use_case 10 12 B not_planned
pr 11 21 "$(commit 'Merge pull request #21')"
pass
p=""
add exit_ok
add is_closed 10
add lists 10 '#11 A' '#21'
add lists 10 '#12 B' 'closed without a pull request'
add says_no_release 10
add comment_count 10 1
add milestone_is 10 ''
add no_milestones
add summary_has '#10 closed, no release'
expect "TC-013 in a repository with no tag and no release, #10 is closed with one comment listing #11 A with #21 and #12 B without a PR, saying no release names it, and no milestone" "$p"

new_fixture
request 10
use_case 10 11 A not_planned
use_case 10 12 B completed
publish v1.3.0 "$(commit 'work')" 2026-12-01T00:00:00Z
pass
p=""
add exit_ok
add is_closed 10
add says_no_release 10
add lists 10 '#11 A' 'closed without a pull request'
add lists 10 '#12 B' 'closed without a pull request'
add milestone_is 10 ''
add no_milestones
add summary_has '#10 closed, no release'
expect "TC-014 with releases published but every descendant closed without a merged PR, #10 is closed with the no-release comment and no milestone" "$p"

echo "held and AI requests"
released_fixture
upd '.issues["10"].labels = ["type:request", "factory-hold"]'
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
expect "TC-015 a finished request labelled factory-hold is closed in v1.3.0: the hold stops launches only" "$p"

released_fixture
upd '.issues["10"].labels = ["type:ai-request", "priority:could"]'
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
expect "TC-015 a finished AI request is closed in v1.3.0 like an owner request" "$p"

echo "closed requests are never changed"
released_fixture
close_now 10 # finished, released, closed by hand
request 20
use_case 20 25 E open
close_now 20 # closed with an open descendant
request 30
use_case 30 31 F completed
pr 31 41 "$(G rev-parse v1.3.0)"
pass
p=""
add exit_ok
add writes_on 10 20
add no_comment 10
add milestone_is 10 ''
add is_closed 30
expect "TC-016 closed requests #10 and #20 get no write call, while the open finished request #30 is closed" "$p"

echo "several requests finished before the change"
new_fixture
request 10
use_case 10 11 A completed
request 30
use_case 30 31 F completed
c21=$(commit 'Merge pull request #21')
publish v1.3.0 "$c21" 2026-12-01T00:00:00Z
c41=$(commit 'Merge pull request #41')
publish v1.3.1 "$c41" 2026-12-10T00:00:00Z
pr 11 21 "$c21"
pr 31 41 "$c41"
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
add is_closed 30
add heads_are 30 'Released in v1.3.1'
add milestone_is 30 v1.3.1
expect "TC-017 two requests finished before any pass are both closed by the first pass, #10 in v1.3.0 and #30 in v1.3.1, each with its own comment and milestone" "$p"

echo "a reopened request"
reopened_fixture() { # #10 closed by a first pass in v1.3.0, then reopened by the owner; p starts with a failed precondition
  released_fixture
  pass
  p=""
  [ "$(q '.issues["10"].state')" = closed ] || p="precondition: the first pass did not close #10"$'\n'
  reopen 10
}
reopened_fixture
pass
add exit_ok
add is_open 10
add writes_on 10
pass
add exit_ok
add is_open 10
add writes_on 10
add heads_are 10 'Released in v1.3.0'
expect "TC-018 a request reopened by the owner after the factory closed it in v1.3.0, with no new descendant, stays open and gets no write on two passes" "$p"

released_fixture
touch "$FIX/same-second"
pass
p=""
[ "$(q '.issues["10"].state')" = closed ] || p="precondition: the first pass did not close #10"$'\n'
same=$(q '.issues["10"] | (.comments[-1].created_at == ([.events[] | select(.event == "closed")][-1].created_at))')
[ "$same" = true ] || p+="precondition: the close of #10 does not share the second of its closing comment"$'\n'
reopen 10
pass
add exit_ok
add is_open 10
add writes_on 10
pass
add exit_ok
add is_open 10
add writes_on 10
add heads_are 10 'Released in v1.3.0'
expect "TC-018 a request closed in the same second as its closing comment, then reopened with no new descendant, stays open and gets no write on two passes" "$p"

reopened_fixture
use_case 10 14 C completed
c24=$(commit 'Merge pull request #24')
pr 14 24 "$c24"
publish v1.4.0 "$c24" 2026-12-20T00:00:00Z
pass
add exit_ok
add is_closed 10
add heads_are 10 $'Released in v1.3.0\nReleased in v1.4.0'
add lists 10 '#14 C' '#24'
add lists 10 '#11 A' '#21'
add milestone_is 10 v1.4.0
expect "TC-019 a new use case #14 merged in v1.4.0 closes the reopened #10 again with a new comment Released in v1.4.0, the v1.3.0 comment kept, and the milestone v1.4.0" "$p"

reopened_fixture
use_case 10 14 C not_planned
pass
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
expect "TC-020 a reopened #10 with a new descendant closed without a PR closes again in v1.3.0 without a second Released in v1.3.0 comment" "$p"

new_fixture
request 10
use_case 10 11 A completed
use_case 10 12 B not_planned
pr 11 21 "$(commit 'Merge pull request #21')"
pass
p=""
[ "$(q '.issues["10"].state')" = closed ] || p+="precondition: the first pass did not close #10"$'\n'
reopen 10
use_case 10 14 C not_planned
pass
add exit_ok
add is_closed 10
add comment_count 10 1
add says_no_release 10
expect "TC-020 a reopened #10 in a repository without release closes again without a second no-release comment" "$p"

echo "unreadable information"
two_requests_fixture() { # #10 (use cases #11, #12) and #30 (use case #31, PR #41), all in v1.3.0
  released_fixture
  request 30
  use_case 30 31 F completed
  pr 31 41 "$(G rev-parse v1.3.0)"
}
two_requests_fixture
fail_on 'issues/10/sub_issues'
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add writes_on 10
add is_closed 30
expect "TC-022 when #10's sub-issues cannot be read, #10 stays open with nothing posted and #30 is closed" "$p"
heal
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
expect "TC-023 once the sub-issues read works again, the next pass closes #10 in v1.3.0" "$p"

two_requests_fixture
fail_on 'number=11'
pass
p=""
add exit_ok
add is_open 10
add writes_on 10
add is_closed 30
expect "TC-022 when the pull requests of descendant #11 cannot be read, #10 stays open with nothing posted and #30 is closed" "$p"
heal
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
expect "TC-023 once the pull requests read works again, the next pass closes #10" "$p"

two_requests_fixture
fail_on '/releases'
pass
p=""
add exit_ok
add is_open 10
add no_writes
expect "TC-022 when the releases cannot be read, #10 stays open and nothing is posted" "$p"
heal
pass
p=""
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
expect "TC-023 once the releases read works again, the next pass closes #10" "$p"

two_requests_fixture
pr 12 26 0123456789abcdef0123456789abcdef01234567 # a merge commit git does not know: the containment check fails
pass
p=""
add exit_ok
add is_open 10
add writes_on 10
add is_closed 30
expect "TC-022 when git cannot tell whether a tag contains a merge commit, #10 stays open with nothing posted and #30 is closed" "$p"

echo "an interrupted closing"
released_fixture
fail_on 'milestone'
pass
p=""
add exit_ok
add is_open 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 ''
heal
pass
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
expect "TC-024 when setting the milestone fails after the comment, #10 stays open; the next pass sets the milestone and closes it without a second comment" "$p"

released_fixture
fail_on 'issue comment 10'
pass
p=""
add exit_ok
add is_open 10
add no_comment 10
add milestone_is 10 ''
heal
pass
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
expect "TC-024 when posting the comment fails, nothing is posted; the next pass posts it once and closes #10" "$p"

released_fixture
fail_on 'issue close 10'
pass
p=""
add exit_ok
add is_open 10
add heads_are 10 'Released in v1.3.0'
add milestone_is 10 v1.3.0
heal
pass
add exit_ok
add is_closed 10
add heads_are 10 'Released in v1.3.0'
expect "TC-024 when the close call fails, comment and milestone stay; the next pass only closes #10, with still one comment" "$p"

echo "the dry run and the summary"
summary_fixture() { # #10 released in v1.3.0; #40 waiting for a release; #50 finished with no pull request
  released_fixture
  request 40
  use_case 40 41 G completed
  pr 41 61 "$(commit 'Merge pull request #61')"
  request 50
  use_case 50 51 H not_planned
}
summary_fixture
VIA_FACTORY=1 pass --dry-run
p=""
add exit_ok
add summary_has '#10 closed, released in v1.3.0'
add summary_has '#40 finished, waiting for a release'
add summary_has '#50 closed, no release'
add no_writes
add is_open 10
add no_comment 10
add milestone_is 10 ''
add no_milestones
expect "TC-025 factory supervise --dry-run prints the closed, waiting and no-release lines, writes nothing, and #10 stays open" "$p"
dry=$(closing_lines)
pass
p=""
add exit_ok
real=$(closing_lines)
[ -n "$real" ] && [ "$real" = "$dry" ] || p+="the real pass printed:"$'\n'"${real:-(nothing)}"$'\n'"the dry run printed:"$'\n'"${dry:-(nothing)}"$'\n'
expect "TC-026 a real pass prints the same request lines as the dry run on the same state" "$p"

new_fixture
request 10
use_case 10 11 A open
request 20
request 30
use_case 30 31 F completed
close_now 30
publish v1.3.0 "$(commit 'work')" 2026-12-01T00:00:00Z
pass
p=""
add exit_ok
add no_summary_of 10
add no_summary_of 20
add no_summary_of 30
expect "TC-027 an unfinished request, a request without sub-issues and a closed request get no summary line" "$p"

echo "documentation"
section() { awk -v h="$2" '$0 == h {on = 1; next} on && /^## / {exit} on' "$1"; }
sentences() { sed 's/\([.;]\) /\1\n/g'; }
FOLLOW=$(section docs/OPERATING.md '## Following a change')
p=""
[ -n "$FOLLOW" ] || p+="docs/OPERATING.md has no section Following a change"$'\n'
sentences <<<"$FOLLOW" | grep -i 'request' | grep -iE 'clos' | grep -qi 'published release' ||
  p+="Following a change does not say that a request closes by itself once all its work is in a published release"$'\n'
sentences <<<"$FOLLOW" | grep -i 'comment' | grep -qi 'milestone' ||
  p+="Following a change does not say that the version is in a comment and a milestone"$'\n'
grep -F 'Milestones' <<<"$FOLLOW" | grep -qF 'vX.Y.Z' ||
  p+="Following a change does not say that a release's requests are listed from Issues → Milestones → vX.Y.Z"$'\n'
expect "TC-028 docs/OPERATING.md, Following a change, says a request closes once its work is in a published release, with a comment and a milestone, listed from Milestones → vX.Y.Z" "$p"

SUP=$(section core/docs/WORKFLOW.md '## Supervisor and repair')
p=""
[ -n "$SUP" ] || p+="core/docs/WORKFLOW.md has no section Supervisor and repair"$'\n'
sentences <<<"$SUP" | grep -iE 'clos' | grep -i 'finished request' | grep -qi 'release' ||
  p+="Supervisor and repair does not say that the supervisor closes finished requests in their release"$'\n'
sentences <<<"$SUP" | grep -i 'summary' | grep -i 'request' | grep -qiE 'clos|waiting for a release' ||
  p+="Supervisor and repair does not say that the summary lists the requests closed and waiting"$'\n'
expect "TC-029 core/docs/WORKFLOW.md, Supervisor and repair, says the supervisor closes finished requests and its summary lists them" "$p"

ENTRY='The supervisor closes a request once all its work is merged and published in a release, with a `Released in vX.Y.Z` comment and the milestone of that version.'
p=""
# The fragment until the daily release, CHANGELOG.md after it: both are read together.
# Read whole before the search: grep -q at the end of a pipe exits at its match, and pipefail fails the writer it cuts (#230).
text=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qxF -- "- $ENTRY" <<<"$text" ||
  p+="neither CHANGELOG.md nor a changelog.d/ fragment has the entry: - $ENTRY"$'\n'
for f in changelog.d/*.md; do
  [ "$f" != changelog.d/README.md ] && grep -qF -- "$ENTRY" "$f" || continue
  grep -qxF '### Changes' "$f" || p+="$f has the entry outside a ### Changes section"$'\n'
  bash tools/release.sh check "$f" >/dev/null 2>&1 || p+="$f does not pass tools/release.sh check"$'\n'
done
expect "TC-030 the changelog has the entry: the supervisor closes a request once all its work is merged and published in a release" "$p"

# Not a test case: the supervisor's checkout holds every tag and merge commit, so the containment check can run.
p=""
awk '/uses: actions\/checkout/ {on = 1} on' templates/github/workflows/factory-supervisor.yml | grep -qE '^\s*fetch-depth:\s*0\b' ||
  p="templates/github/workflows/factory-supervisor.yml does not check out with fetch-depth: 0"
expect "the supervisor workflow template checks out the whole history (fetch-depth: 0) for the containment check" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
