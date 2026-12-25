#!/usr/bin/env bash
# #108 (FR-MERGEUPDATE-001 to FR-MERGEUPDATE-016): at the merge stage, a ready pull request whose branch is behind
# the base branch is updated from it, its conflicts resolved under the rules of the earlier merges, the whole suite
# run and the checks of the updated head read again before it is merged; a resolution by the merge agent adds one
# review round; a third conflict, a locked test changed by a side, a sensitive file or markers left stop for the owner.
# Offline: each case has its own bare origin and clone, the real factory (.factory/core/bin/factory run), and stubs for
# `gh` (issue and pull request comments, the checks of the pushed head, the merge request) and `claude` (the merge
# agent records the files it was given and resolves them, the reviewers, the triage and the developer write fixed
# output). Every stub call and suite run of interest is one line of $PCDIR/events, in order.
# #225 (FR-MERGEUPDATE-019, TC-025 to TC-028): a suite failure after an agent-resolved update gives one review round,
# the one after implement; a later agent-resolved update needs its own.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT FACTORY_MAX_ROUNDS
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
nope() { ! "$@"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# A progress comment: first line the factory marker, second line the progress marker.
# shellcheck disable=SC2089,SC2090 # a jq expression, used as such
ISPROG='(.body | split("\n") | (.[0] == "<!-- agent-factory -->") and ((.[1] // "") | startswith("<!-- factory-progress ")))'
# shellcheck disable=SC2089,SC2090
ISSTOP='(.body | split("\n") | (.[1] // "") | startswith("<!-- factory-stop "))'

# ---- stubs ----
BIN=$WORK/bin; mkdir -p "$BIN"; PCDIR=$WORK/pc; mkdir -p "$PCDIR"; export PCDIR
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
# Stub gh. Comments of issue n are in $PCDIR/comments-<n>.json, those of pull request p in comments-pr<p>.json
# ([{id, body}]). The scenario files of $PCDIR:
#   main-head          the base branch's head: a pushed head that contains it is "new" (updated), any other "old"
#   checks-<side>.<k>  the JSON answer to the k-th `gh pr checks` call on a head of that side (the last one repeats);
#                      none: one passing check, build
#   merge-fail         every merge request fails with this text; merge-fail-once: only the first one
#   later              a commit that the first failed merge request pushes to main on origin (the base moves then)
# Events: "checks <side> <none|pending|fail|pass>", "merge <side> <ok|fail>". $PCDIR/merged: "<head asked> <origin head>".
P=$PCDIR
ev() { echo "$*" >>"$P/events"; }
store() { printf '%s/comments-%s.json' "$P" "$1"; }
next() { local f="$P/$1" n; n=$(cat "$f" 2>/dev/null || echo "$2"); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
add() {
  local f id; f=$(store "$1"); [ -s "$f" ] || echo '[]' >"$f"; id=$(next comment-id 5000)
  jq --argjson id "$id" --arg b "$2" '. + [{id: $id, body: $b}]' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; echo "$id"
}
issue_of_comment() {
  local f; for f in "$P"/comments-*.json; do
    [ -e "$f" ] || continue
    if jq -e --argjson id "$1" 'any(.[]; .id == $id)' "$f" >/dev/null; then f=${f##*/comments-}; echo "${f%.json}"; return 0; fi
  done; return 1
}
origin_head() { git ls-remote origin "refs/heads/$PC_BR" | cut -f1; }
side_of() { # side_of <commit>: new when it contains the base branch's head
  local mh; mh=$(cat "$P/main-head" 2>/dev/null || true)
  if [ -n "$mh" ] && [ -n "$1" ] && git merge-base --is-ancestor "$mh" "$1" 2>/dev/null; then echo new; else echo old; fi
}
if [ "$1" = api ]; then
  shift; method="" path="" body="" has_body=0 filter=""
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift ;;
      -F|-f|--field|--raw-field)
        case $2 in body=@-) body=$(cat); has_body=1 ;; body=@*) body=$(cat "${2#body=@}"); has_body=1 ;; body=*) body=${2#body=}; has_body=1 ;; esac
        shift ;;
      --input) if [ "$2" = - ]; then body=$(jq -r '.body // ""'); else body=$(jq -r '.body // ""' "$2"); fi; has_body=1; shift ;;
      -q|--jq) filter=$2; shift ;;
      -H|--header|-t|--template|--cache|--hostname|-p|--preview) shift ;;
      -*) ;;
      *) [ -n "$path" ] || path=${1#/} ;;
    esac
    shift
  done
  if [ -z "$method" ]; then if [ "$has_body" = 1 ]; then method=POST; else method=GET; fi; fi
  out='{}'
  if [[ $path =~ actions/jobs/([0-9]+)/logs$ ]]; then
    printf '2026-12-24T10:00:00.0000000Z Run build\n2026-12-24T10:00:01.0000000Z FAIL build: the cart total is wrong (job %s)\n' "${BASH_REMATCH[1]}"; exit 0
  elif [[ $path =~ issues/([0-9]+)/comments$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$method" = GET ]; then out=$(cat "$(store "$n")" 2>/dev/null || echo '[]')
    else id=$(add "$n" "$body"); out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}'); fi
  elif [[ $path =~ issues/comments/([0-9]+)$ ]]; then
    id=${BASH_REMATCH[1]}
    if ! n=$(issue_of_comment "$id"); then echo '{"message":"Not Found"}'; echo "HTTP 404: Not Found" >&2; exit 1; fi
    f=$(store "$n")
    case $method in
      PATCH|POST|PUT)
        jq --argjson id "$id" --arg b "$body" 'map(if .id == $id then .body = $b else . end)' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
        out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}') ;;
      DELETE) jq --argjson id "$id" 'map(select(.id != $id))' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; out='' ;;
      *) out=$(jq -c --argjson id "$id" '.[] | select(.id == $id)' "$f") ;;
    esac
  elif [[ $path =~ issues/[0-9]+/sub_issues ]]; then if [ "$method" = GET ]; then out='[]'; fi
  elif [[ $path =~ issues/[0-9]+/parent$ ]]; then exit 1
  elif [[ $path =~ issues/([0-9]+)$ ]]; then out=$(jq -cn --argjson n "${BASH_REMATCH[1]}" '{id: 900, number: $n}')
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; elif [ -n "$out" ]; then printf '%s\n' "$out"; fi
  exit 0
fi
body_of() { # body_of <args>: the --body-file or --body of a comment command
  local body=""
  while [ $# -gt 0 ]; do case $1 in --body-file|-F) if [ "$2" = - ]; then body=$(cat); else body=$(cat "$2"); fi; shift ;; --body|-b) body=$2; shift ;; esac; shift; done
  printf '%s' "$body"
}
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "issue view")
    n=$3
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      jq -cn --argjson n "$n" '{number: $n, title: "Add items to the cart", body: "As a shopper I want to add items.", author: {login: "owner"}, comments: []}'
    elif [[ " $* " == *" body,author "* ]]; then echo '{"body": "As a shopper I want to add items.", "author": {"login": "owner"}}'
    elif [[ " $* " == *" title "* ]]; then echo "Add items to the cart"
    elif [[ " $* " == *" state "* ]]; then echo OPEN
    fi ;;
  "issue comment") n=$3; shift 3; add "$n" "$(body_of "$@")" >/dev/null ;;
  "issue edit") echo "$*" >>"$P/edits-$3" ;;
  "issue create") echo "https://github.com/owner/repo/issues/999" ;;
  "pr create") echo "https://github.com/owner/repo/pull/12" ;;
  "pr comment") n=$3; shift 3; add "pr$n" "$(body_of "$@")" >/dev/null ;;
  "pr view")
    if [[ " $* " == *headRefOid* ]]; then origin_head
    elif [ -e "$P/merged" ]; then echo MERGED
    else echo OPEN; fi ;;
  "pr checks")
    side=$(side_of "$(origin_head)")
    k=$(next "n-$side" 0)
    while [ "$k" -gt 1 ] && [ ! -e "$P/checks-$side.$k" ]; do k=$((k - 1)); done
    out=$(cat "$P/checks-$side.$k" 2>/dev/null || echo '[{"name":"build","bucket":"pass","state":"SUCCESS","link":""}]')
    if jq -e 'length == 0' <<<"$out" >/dev/null; then ev "checks $side none"
    elif jq -e 'any(.[]; .bucket == "pending")' <<<"$out" >/dev/null; then ev "checks $side pending"
    elif jq -e 'any(.[]; .bucket == "fail")' <<<"$out" >/dev/null; then ev "checks $side fail"
    else ev "checks $side pass"; fi
    printf '%s\n' "$out" ;;
  "pr merge")
    asked=""; a=("$@")
    for ((i = 0; i < ${#a[@]}; i++)); do [ "${a[i]}" != --match-head-commit ] || asked=${a[i + 1]}; done
    side=$(side_of "$asked"); k=$(next merge-n 0)
    if [ -e "$P/merge-fail" ] || { [ "$k" = 1 ] && [ -e "$P/merge-fail-once" ]; }; then
      ev "merge $side fail"
      msg=$(cat "$P/merge-fail" 2>/dev/null || cat "$P/merge-fail-once")
      if [ -s "$P/later" ]; then git push -q origin "$(cat "$P/later"):refs/heads/main"; rm -f "$P/later"; fi
      printf '%s\n' "$msg" >&2; exit 1
    fi
    ev "merge $side ok"; echo "$asked $(origin_head)" >"$P/merged" ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent. PC_MODE: mergemarkers (the merge agent writes conflict markers), mergenoop (it changes nothing),
# reviewblock (the standards reviewer raises a finding, which the triage makes blocking).
# The merge agent appends the files it was given (sorted, one call per line) to $PCDIR/merge-<issue>. It resolves each
# conflicted block keeping both sides (the change's lines, then the base's), except a block where both sides set
# RATE=, which contradict: it keeps the base's side. When the run context names a file for its account, it writes one
# section per file: "Resolution: ..." and, per contradictory block, "Base side kept: ...".
# The developer writes "implemented round<n>" to src/cart.txt. Events: "review" (one per review round), "triage".
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
issue=$(grep -oE 'issue-[0-9]+' <<<"$change" | head -1); issue=${issue#issue-}
out=$(sed -n 's/^- Write your \(findings\|decisions\) to \(.*\)$/\2/p' <<<"$prompt" | head -1)
has() { [[ " ${PC_MODE:-} " == *" $1 "* ]]; }
count() { local f="$PCDIR/count-$issue-$1" n; n=$(cat "$f" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
resolve() { # resolve <file> <side file for the contradictions>
  awk -v side="$2" '
    /^<<<<<<< / && st == 0 {st = 1; ours = ""; theirs = ""; next}
    st == 1 && /^\|\|\|\|\|\|\|/ {st = 2; next}
    (st == 1 || st == 2) && /^=======$/ {st = 3; next}
    st == 3 && /^>>>>>>> / {
      if (ours ~ /^RATE=/ && theirs ~ /^RATE=/) {
        printf "%s", theirs; o = ours; t = theirs; sub(/\n.*/, "", o); sub(/\n.*/, "", t)
        print "the RATE= line: the change sets " o " and the base sets " t ", they contradict" >>side
      } else printf "%s%s", ours, theirs
      st = 0; next
    }
    st == 1 {ours = ours $0 "\n"; next}
    st == 2 {next}
    st == 3 {theirs = theirs $0 "\n"; next}
    {print}' "$1" >"$1.resolved" && mv "$1.resolved" "$1"
}
case "$prompt" in
  *"## Merge conflict resolver"*)
    files=$(sed -n 's/^- Merging .* stopped on conflicts in: //p' <<<"$prompt" | head -1)
    record=$(sed -n 's/^- Write your account to \(.*\)$/\1/p' <<<"$prompt" | head -1); record=${record//\`/}; record=${record%% *}
    # shellcheck disable=SC2086
    printf '%s\n' $files | sort | paste -sd' ' >>"$PCDIR/merge-$issue"
    account=""
    for f in $files; do
      if has mergenoop; then :
      elif has mergemarkers; then printf '<<<<<<< ours\nx\n=======\ny\n>>>>>>> theirs\n' >"$f"
      else
        side=$(mktemp); resolve "$f" "$side"
        if [ -s "$side" ]; then
          account+="## $f"$'\n'"Resolution: the stub kept the base's RATE and both sides of the other blocks"$'\n'
          while IFS= read -r l; do account+="Base side kept: $l"$'\n'; done <"$side"
        else
          account+="## $f"$'\n'"Resolution: the stub kept both sides of every block"$'\n'
        fi
        rm -f "$side"
      fi
    done
    [ -z "$record" ] || [ -z "$account" ] || { mkdir -p "$(dirname "$record")"; printf '%s' "$account" >"$record"; } ;;
  *"spec axis"*)
    echo review >>"$PCDIR/events"
    echo '[]' >"$out" ;;
  *"standards axis"*)
    if has reviewblock; then echo '[{"file":"src/cart.txt","line":1,"category":"bug","body":"the merged total drops the discount"}]' >"$out"
    else echo '[]' >"$out"; fi ;;
  *"## Review triage"*)
    echo triage >>"$PCDIR/events"
    review=$(sed -n 's/^- Review to triage: //p' <<<"$prompt" | head -1)
    if has reviewblock; then jq '[.[] | {id, blocking: true, fix: "code", reason: "the update broke the total"}]' "$review" >"$out"
    else jq '[.[] | {id, blocking: false, reason: "style", followup: "none"}]' "$review" >"$out"; fi ;;
  *"## Developer"*)
    n=$(count implement)
    mkdir -p src; echo "implemented round$n" >src/cart.txt ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

# ---- the template repository: the factory installed, a flat project ----
git init -q --bare -b main "$WORK/template.git"
T=$WORK/template; mkdir -p "$T/src"; cd "$T"
G init -q -b main; echo base >src/base.txt; G add -A; G commit -q -m init
G remote add origin "$WORK/template.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$T" >/dev/null
# The suite: one event per run; $PCDIR/suite-fail makes the next run fail once, with 200 lines of output.
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='^tests/.*\.test\.sh$'
project_tests() {
  echo suite >>"$PCDIR/events"
  if [ -e "$PCDIR/suite-fail" ]; then
    rm -f "$PCDIR/suite-fail"
    local i; for i in $(seq 1 199); do echo "suite line $i"; done; echo "FAIL cart totals"; return 1
  fi
  local t; for t in tests/*.test.sh; do [ -e "$t" ] || continue; bash "$t" >/dev/null 2>&1 || return 1; done
}
EOF
G add -A; G commit -q -m factory; G push -q origin main

# ---- helpers: one case ----
# new_case: a fresh issue I, its own origin and clone R (the current directory), change folder C, work branch BR,
# and an empty scenario.
I="" R="" C="" BR="" OLD_HEAD="" MAIN_HEAD="" MODE="" RC=0 LOG="" AFTER_STATUS="" AFTER_MERGING="" RUN_EVENTS="" STATE_EXTRA='{}'
new_case() {
  I=$(fresh_issue)
  git clone -q --bare "$WORK/template.git" "$WORK/origin-$I.git"
  R=$WORK/repo-$I; git clone -q "$WORK/origin-$I.git" "$R"; cd "$R"
  C="docs/changes/2026-12-01-1200-issue-$I-add-items-to-the-cart"; BR="ai-dev/issue-$I"; MODE="" STATE_EXTRA='{}'
  rm -f "$PCDIR"/events "$PCDIR"/checks-* "$PCDIR"/n-* "$PCDIR"/merge-n "$PCDIR"/merge-fail* "$PCDIR"/merged \
    "$PCDIR"/later "$PCDIR"/main-head "$PCDIR"/suite-fail "$PCDIR"/comments-pr*.json
  touch "$PCDIR/events"
  MAIN_HEAD=$(git rev-parse main); echo "$MAIN_HEAD" >"$PCDIR/main-head"
}
# put <path> <content>: writes the content (printf %b escapes); - deletes the file.
put() {
  if [ "$2" = - ]; then G rm -q -f -- "$1"; else mkdir -p "$(dirname "$1")"; printf '%b' "$2" >"$1"; fi
}
# on_main <message> [<path> <content>]...: a commit on main, pushed. MAIN_HEAD is main after it.
on_main() {
  local m=$1; shift
  G switch -q main
  while [ $# -gt 0 ]; do put "$1" "$2"; shift 2; done
  G add -A; G commit -q -m "$m"; G push -q origin main
  MAIN_HEAD=$(git rev-parse main); echo "$MAIN_HEAD" >"$PCDIR/main-head"
}
# later_on_main <message> [<path> <content>]...: a commit on main that is not pushed: the first failed merge request
# pushes it (the base moves then). MAIN_HEAD is that commit.
later_on_main() {
  local m=$1; shift
  G switch -q main
  while [ $# -gt 0 ]; do put "$1" "$2"; shift 2; done
  G add -A; G commit -q -m "$m"
  MAIN_HEAD=$(git rev-parse main); echo "$MAIN_HEAD" >"$PCDIR/main-head"; echo "$MAIN_HEAD" >"$PCDIR/later"
  G reset -q --hard HEAD~1
}
# ready_change [<path> <content>]...: the change at the merge stage with pull request #12 ready: its TDD red commit
# with the test files given (tests/..., by default tests/cart.test.sh) and tests.lock, then its implementation with
# the other files; state.json at merge, round 1, with STATE_EXTRA (JSON) added. Pushed; OLD_HEAD is its head.
ready_change() {
  local args=("$@") i locked tests=0
  G switch -q -c "$BR" main; mkdir -p "$C"
  for ((i = 0; i < ${#args[@]}; i += 2)); do
    case ${args[i]} in tests/*) put "${args[i]}" "${args[i + 1]}"; tests=1 ;; esac
  done
  [ "$tests" = 1 ] || put tests/cart.test.sh '# TC-001 the cart shows the added item\ntrue\n'
  printf '| TC-001 | FR-CART-001 | x |\n' >"$C/testcases.md"
  jq -n --argjson i "$I" '{issue: $i, stage: "implement", round: 0, series_start: 0, pr: ""}' >"$C/state.json"
  G add -A
  locked=$(git diff --cached --name-only --diff-filter=d main | grep -E '^tests/.*\.test\.sh$' | sort -u || true)
  # shellcheck disable=SC2086
  [ -z "$locked" ] || sha256sum $locked >"$C/tests.lock"
  G add -A; G commit -q -m "test: failing tests for #$I (TDD red)"
  for ((i = 0; i < ${#args[@]}; i += 2)); do
    case ${args[i]} in tests/*) ;; *) put "${args[i]}" "${args[i + 1]}" ;; esac
  done
  jq -n --argjson i "$I" --argjson x "$STATE_EXTRA" '{issue: $i, stage: "merge", round: 1, series_start: 0, pr: "12"} + $x' >"$C/state.json"
  G add -A; G commit -q -m "feat: implement #$I (round 1)"
  G push -q origin "$BR"
  OLD_HEAD=$(git rev-parse HEAD)
  G switch -q main; G branch -q -D "$BR"
}
# run_factory [factory arguments]: the factory on issue I. Log in LOG, exit status in RC, this run's events in
# RUN_EVENTS; the working tree's state (git status, MERGE_HEAD) right after the run in AFTER_STATUS and AFTER_MERGING.
run_factory() {
  local before
  LOG=$WORK/run-$I-$RANDOM.log; RC=0
  before=$(wc -l <"$PCDIR/events")
  env PC_MODE="$MODE" PC_BR="$BR" FACTORY_LOG_DIR="$WORK/logs/$I" FACTORY_SECURITY=0 FACTORY_CHECKS_GRACE=0 FACTORY_CHECKS_POLL=0 \
    .factory/core/bin/factory run "$I" "$@" >"$LOG" 2>&1 </dev/null || RC=$?
  [ -z "${MU_DEBUG:-}" ] || tail -15 "$LOG" >&2 # MU_DEBUG=1: the end of the run's log
  RUN_EVENTS=$(tail -n +"$((before + 1))" "$PCDIR/events")
  AFTER_STATUS=$(git status --porcelain)
  AFTER_MERGING=$(git rev-parse -q --verify MERGE_HEAD || true)
  git merge --abort >/dev/null 2>&1 || true
  git reset -q --hard; git clean -fdq
  git fetch -q origin
}

# ---- helpers: reading the result ----
# The work branch as the run left it, locally: after the merge, origin no longer has it.
state() { git show "$BR:$C/state.json" 2>/dev/null; }
stage_is() { [ "$(state | jq -r .stage)" = "$1" ]; }
count_is() { [ "$(state | jq -r '.conflict_resolutions // 0')" = "$1" ]; }
origin_state() { git show "origin/$BR:$C/state.json" 2>/dev/null; }
# state_at_first <stage>: state.json of the first commit after OLD_HEAD whose stage is <stage>
state_at_first() {
  local c; for c in $(git rev-list --reverse "$OLD_HEAD..$BR"); do
    if [ "$(git show "$c:$C/state.json" 2>/dev/null | jq -r .stage)" = "$1" ]; then git show "$c:$C/state.json"; return 0; fi
  done; return 1
}
# commit_at_first <stage>: that commit
commit_at_first() {
  local c; for c in $(git rev-list --reverse "$OLD_HEAD..$BR"); do
    if [ "$(git show "$c:$C/state.json" 2>/dev/null | jq -r .stage)" = "$1" ]; then echo "$c"; return 0; fi
  done; return 1
}
merged_head() { cut -d' ' -f1 "$PCDIR/merged" 2>/dev/null || true; }   # the head the merge request named
merged_origin() { cut -d' ' -f2 "$PCDIR/merged" 2>/dev/null || true; } # origin's head when the merge was asked
was_merged() { [ -s "$PCDIR/merged" ] && [ "$RC" = 0 ] && stage_is "done"; }
# update_merge_in <head>: a merge commit after OLD_HEAD, up to <head>, with main's head as a parent
update_merge_in() {
  local m; for m in $(git rev-list --merges "$OLD_HEAD..$1" 2>/dev/null); do
    git rev-list --parents -n 1 "$m" | grep -qw "$MAIN_HEAD" && return 0
  done; return 1
}
has_file() { git cat-file -e "$1:$2" 2>/dev/null; }                # has_file <commit> <path>
file_at() { git show "$1:$2"; }
file_is() { [ "$(file_at "$1" "$2")" = "$(printf '%b' "$3")" ]; } # file_is <commit> <path> <content>
events_are() { [ "$RUN_EVENTS" = "$(printf '%b' "$1")" ]; }       # events_are <lines, \n-separated>
event_count() { grep -cxE -- "$1" <<<"$RUN_EVENTS" || true; }      # event_count <regex>
no_event() { [ "$(event_count "$1")" = 0 ]; }
# before_event <regex a> <regex b>: the first a comes before the first b, and both happen
before_event() {
  local a b
  a=$(grep -nxE -- "$1" <<<"$RUN_EVENTS" | head -1 | cut -d: -f1); b=$(grep -nxE -- "$2" <<<"$RUN_EVENTS" | head -1 | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
merge_calls() { cat "$PCDIR/merge-$I" 2>/dev/null || true; }       # one line per merge agent run: its files
no_merge_agent() { [ -z "$(merge_calls)" ]; }
comments() { cat "$PCDIR/comments-$I.json" 2>/dev/null || echo '[]'; }
pr_comments() { cat "$PCDIR/comments-pr12.json" 2>/dev/null || echo '[]'; }
stop_bodies() { comments | jq -r ".[] | select($ISSTOP) | .body"; }
stop_body() { comments | jq -r "[.[] | select($ISSTOP)] | last | .body // \"\""; }
stopped_with() { [ "$RC" = 0 ] && grep -qF "\"reason\":\"$1\"" <<<"$(stop_body)"; }   # stopped_with <reason>
no_stop() { [ -z "$(stop_bodies)" ]; }
stop_says() { grep -qiF -- "$1" <<<"$(stop_body)"; }
labelled() { grep -qE -- "--add-label $1( |$)" "$PCDIR/edits-$I" 2>/dev/null; }
# bodies of the issue's comments that are neither progress nor stop comments, and of the pull request's comments
plain_comments() { comments | jq -c "[.[] | select(($ISPROG | not) and ($ISSTOP | not)) | .body]"; }
# with_all <json array of bodies> <text>...: how many bodies contain every text
with_all() {
  local bodies=$1; shift
  jq --args '[.[] | . as $b | select(all($ARGS.positional[]; . as $t | $b | contains($t)))] | length' "$@" <<<"$bodies"
}
issue_resolution_comments() { with_all "$(plain_comments)" "$@"; }
pr_resolution_comments() { with_all "$(pr_comments | jq -c '[.[].body]')" "$@"; }
# only_merge_notice: the issue's plain comments are the merge notice alone, and the pull request has no comment
only_merge_notice() {
  [ "$(plain_comments | jq '[.[] | select(contains("merged into") | not)] | length')" = 0 ] && [ "$(pr_comments | jq length)" = 0 ]
}
short() { git rev-parse --short "$1"; }
# nothing_committed: no merge commit after OLD_HEAD, main not merged, the working tree clean, no merge in progress
nothing_committed() {
  [ -z "$(git rev-list --merges "$OLD_HEAD..$BR")" ] && ! git merge-base --is-ancestor "$MAIN_HEAD" "$BR" &&
    [ -z "$AFTER_STATUS" ] && [ -z "$AFTER_MERGING" ]
}
# conflicts_with_main: the set-up is real: merging main into the pushed branch stops on a conflict
conflicts_with_main() {
  local d rc=1; d=$(mktemp -d) || return 1
  git worktree add -q --detach "$d" "origin/$BR" >/dev/null 2>&1 || return 1
  git -C "$d" -c user.name=t -c user.email=t@t merge --no-commit "origin/main" >/dev/null 2>&1 || true
  [ -z "$(git -C "$d" diff --name-only --diff-filter=U)" ] || rc=0
  git -C "$d" merge --abort >/dev/null 2>&1 || true; git worktree remove -f "$d" >/dev/null 2>&1
  return $rc
}
# chk <name> <bucket> [link]: one check as `gh pr checks --json name,bucket,state,link` prints it
chk() {
  jq -cn --arg n "$1" --arg b "$2" --arg l "${3:-}" \
    '{name: $n, bucket: $b, link: $l, state: ({pass: "SUCCESS", fail: "FAILURE", pending: "IN_PROGRESS"}[$b])}'
}
serve() { local f=$1; shift; printf '%s\n' "$@" | jq -cs . >"$PCDIR/checks-$f"; }   # serve <side>.<k> <check>...
FAILED_BUILD=$(chk build fail "https://github.com/owner/repo/actions/runs/7/job/71")

# ==== behind, no conflict ====
echo "a behind branch without conflict is updated, checked and merged (TC-001)"
new_case
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
serve old.1 "$FAILED_BUILD"   # the old head's checks are red: only the updated head's may count
run_factory
M=$(merged_head)
check "TC-001 the pull request is merged and the run ends at done" was_merged
check "TC-001 the merged head holds a merge commit with main's head as a parent" update_merge_in "${M:-none}"
check "TC-001 the merged head holds main's docs/other.txt" has_file "${M:-none}" docs/other.txt
check "TC-001 the merged head is the one pushed to origin" test "${M:-none}" = "$(merged_origin)"
check "TC-001 the suite ran once after the update, then the updated head's checks were read, then the merge was asked" \
  events_are 'suite\nchecks new pass\nmerge new ok'
check "TC-001 no review stage ran" no_event review
check "TC-001 the conflict resolution count is 0" count_is 0
check "TC-001 no conflict comment on the issue or the pull request" only_merge_notice

echo "a branch that is not behind is merged as before (TC-002)"
new_case
ready_change src/cart.txt 'cart\n'
run_factory
M=$(merged_head)
# The factory's own commits of the change folder (issue.md, state) are not an update: the code is the branch's.
same_code() { [ -n "$1" ] && git diff --quiet "$OLD_HEAD" "$1" -- . ":(exclude)$C"; }
check "TC-002 the merge is asked for the branch's code as it was before the run" same_code "$M"
check "TC-002 origin's branch head is the head the merge names" test "${M:-none}" = "$(merged_origin)"
check "TC-002 main is not merged into the branch" nope update_merge_in "${M:-none}"
check "TC-002 no merge commit was made" test -z "$(git rev-list --merges "$OLD_HEAD..$BR")"
check "TC-002 the update ran no suite" no_event suite
check "TC-002 the run ends at done" was_merged

# ==== behind, with a conflict ====
echo "a conflict is resolved by the merge agent, reviewed once more and merged (TC-003)"
new_case
on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
ready_change src/cart.txt 'top\nitem=change\nend\n'
on_main "main changes the cart line" src/cart.txt 'top\nitem=main\nend\n'
CAUSE="$(short "$MAIN_HEAD") main changes the cart line"
check "TC-003 set-up: the branch conflicts with main" conflicts_with_main
run_factory
M=$(merged_head)
check "TC-003 the merge agent was given exactly src/cart.txt" test "$(merge_calls)" = src/cart.txt
check "TC-003 src/cart.txt holds both sides' lines" file_is "${M:-none}" src/cart.txt 'top\nitem=change\nitem=main\nend\n'
check "TC-003 the merged head holds the update merge" update_merge_in "${M:-none}"
check "TC-003 the conflict resolution count is 1 when the review round starts" bash -c '[ "$(jq -r ".conflict_resolutions // 0" <<<"$1")" = 1 ]' _ "$(state_at_first review || true)"
check "TC-003 the count is still 1 after the whole run" count_is 1
check "TC-003 one review round ran" test "$(event_count review)" = 1
check "TC-003 it ran before the merge request" before_event review 'merge new ok'
check "TC-003 it reviewed the updated branch" bash -c 'h=$(jq -r ".reviewed_head // empty" <<<"$1"); [ -n "$h" ] && git merge-base --is-ancestor "$2" "$h"' _ "$(state)" "$MAIN_HEAD"
check "TC-003 its triage ran before the merge request" bash -c 'git log --format=%s "$1" | grep -qF "triage round 2"' _ "$BR"
check "TC-003 one issue comment lists src/cart.txt, its causing base commit and the resolution" \
  test "$(issue_resolution_comments src/cart.txt "$CAUSE" "the stub kept both sides of every block")" = 1
check "TC-003 one pull request comment lists the same" \
  test "$(pr_resolution_comments src/cart.txt "$CAUSE" "the stub kept both sides of every block")" = 1
check "TC-003 the run ends at done" was_merged

echo "a blocking finding of the review after a resolution sends the change back to implement (TC-004)"
new_case
on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
ready_change src/cart.txt 'top\nitem=change\nend\n'
on_main "main changes the cart line" src/cart.txt 'top\nitem=main\nend\n'
MODE=reviewblock
run_factory --until triage
check "TC-004 the change is back at implement" stage_is implement
check "TC-004 with the finding in blocking.md" bash -c 'git show "$1:$2/blocking.md" | grep -qF "the merged total drops the discount"' _ "$BR" "$C"
check "TC-004 the pull request is not merged" no_event 'merge .*'
check "TC-004 the review round counted as one round: round 2" bash -c '[ "$(jq -r .round <<<"$1")" = 2 ]' _ "$(state)"

# ==== the merge request fails ====
echo "a merge request refused because the base moved is cured by an update (TC-005)"
new_case
ready_change src/cart.txt 'cart\n'
later_on_main "main moves during the merge" docs/later.txt 'later\n'
echo "GraphQL: Pull Request is not mergeable: the base branch was modified" >"$PCDIR/merge-fail-once"
run_factory
M=$(merged_head)
check "TC-005 no merge-failed stop" nope stopped_with merge-failed
check "TC-005 the branch was updated from main: the merged head holds the update merge" update_merge_in "${M:-none}"
check "TC-005 and main's docs/later.txt" has_file "${M:-none}" docs/later.txt
check "TC-005 and it was pushed to origin" test "${M:-none}" = "$(merged_origin)"
check "TC-005 the first merge request failed, then the suite and the updated head's checks ran, then the merge succeeded" \
  events_are 'checks old pass\nmerge old fail\nsuite\nchecks new pass\nmerge new ok'
check "TC-005 the run ends at done" was_merged
new_case
on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
ready_change src/cart.txt 'top\nitem=change\nend\n'
later_on_main "main changes the cart line during the merge" src/cart.txt 'top\nitem=main\nend\n'
echo "GraphQL: Pull Request is not mergeable: the base branch was modified" >"$PCDIR/merge-fail-once"
run_factory
check "TC-005 with a conflict: the merge agent resolves src/cart.txt" test "$(merge_calls)" = src/cart.txt
check "TC-005 with a conflict: the count is 1" count_is 1
check "TC-005 with a conflict: no merge-failed stop, the run ends at done" was_merged

echo "a merge failure while the branch is not behind stops with merge-failed (TC-006)"
new_case
ready_change src/cart.txt 'cart\n'
echo "GraphQL: Protected branch rules not satisfied: At least 1 approving review is required" >"$PCDIR/merge-fail"
run_factory
check "TC-006 the run stops with merge-failed" stopped_with merge-failed
check "TC-006 labelled factory:needs-human" labelled factory:needs-human
check "TC-006 the stop comment carries the error text" stop_says "At least 1 approving review is required"
check "TC-006 the stop comment no longer asks the owner to update the branch" nope stop_says "update the branch"
check "TC-006 no merge commit was made" test -z "$(git rev-list --merges "$OLD_HEAD..$BR")"
check "TC-006 the count is unchanged" count_is 0

echo "branch protection on an up-to-date branch stops each run, with no retry loop (TC-007)"
new_case
ready_change src/cart.txt 'cart\n'
echo 'GraphQL: Required status check "build" is expected.' >"$PCDIR/merge-fail"
run_factory
check "TC-007 first run: the run stops with merge-failed" stopped_with merge-failed
check "TC-007 first run: one merge request" test "$(event_count 'merge .*')" = 1
check "TC-007 first run: no update (no suite run)" no_event suite
run_factory
check "TC-007 second run: the run stops with merge-failed" stopped_with merge-failed
check "TC-007 second run: one merge request" test "$(event_count 'merge .*')" = 1
check "TC-007 second run: no update (no suite run)" no_event suite
check "TC-007 no merge commit was made" test -z "$(git rev-list --merges "$OLD_HEAD..$BR")"

# ==== the suite or a check fails after the update ====
echo "the suite fails after the update (TC-008)"
new_case
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
touch "$PCDIR/suite-fail"
run_factory --until implement
B=$(commit_at_first implement || true)
check "TC-008 the change goes back to implement" test -n "$B"
check "TC-008 the blocking findings hold the suite's last line" bash -c 'git show "$1:$2/blocking.md" | grep -qF "FAIL cart totals"' _ "${B:-none}" "$C"
check "TC-008 only the end of the output: its first line is absent" bash -c 'git show "$1:$2/blocking.md" >/dev/null && ! git show "$1:$2/blocking.md" | grep -qx "suite line 1"' _ "${B:-none}" "$C"
check "TC-008 the merge request was never sent" no_event 'merge .*'
check "TC-008 the update is pushed to origin" git merge-base --is-ancestor "$MAIN_HEAD" "origin/$BR"

echo "a check of the updated head fails (TC-009)"
new_case
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
serve new.1 "$FAILED_BUILD"
run_factory --until implement
B=$(commit_at_first implement || true)
check "TC-009 the change goes back to implement" test -n "$B"
check "TC-009 with the check build and its log in the findings" bash -c 'git show "$1:$2/blocking.md" | grep -qF build && git show "$1:$2/blocking.md" | grep -qF "FAIL build: the cart total is wrong"' _ "${B:-none}" "$C"
check "TC-009 the updated head's checks were read" test "$(event_count 'checks new fail')" -ge 1
check "TC-009 the merge request was never sent" no_event 'merge .*'

echo "waiting for the checks of the updated head (TC-010)"
new_case
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
serve new.1 "$(chk build pending)"; serve new.2 "$(chk build pending)"; serve new.3 "$(chk build pass)"
run_factory
check "TC-010 the merge is asked only after the green report" \
  events_are 'suite\nchecks new pending\nchecks new pending\nchecks new pass\nmerge new ok'
check "TC-010 the run ends at done" was_merged
new_case
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
echo '[]' >"$PCDIR/checks-new.1"
run_factory
check "TC-010 no checks: the merge is asked straight after the suite" events_are 'suite\nchecks new none\nmerge new ok'
check "TC-010 no checks: the run ends at done" was_merged

# ==== the conflict resolution count ====
echo "a third conflict stops for the owner before resolving (TC-011)"
new_case
on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n' src/tax.txt 'tax=0\n'
STATE_EXTRA='{"conflict_resolutions": 2}'
ready_change src/cart.txt 'top\nitem=change\nend\n' src/tax.txt 'tax=change\n'
on_main "main: cart rate" src/cart.txt 'top\nitem=main\nend\n'; CART_CAUSE="$(short "$MAIN_HEAD") main: cart rate"
on_main "main: tax rule" src/tax.txt 'tax=main\n'; TAX_CAUSE="$(short "$MAIN_HEAD") main: tax rule"
run_factory
line_with() { grep -F -- "$1" <<<"$(stop_body)" | grep -qF -- "$2"; } # line_with <file> <cause>: on one line
check "TC-011 the run stops with merge-conflict" stopped_with merge-conflict
check "TC-011 labelled factory:needs-human" labelled factory:needs-human
check "TC-011 the comment names src/cart.txt with its causing commit" line_with src/cart.txt "$CART_CAUSE"
check "TC-011 the comment names src/tax.txt with its causing commit" line_with src/tax.txt "$TAX_CAUSE"
check "TC-011 the merge agent was never called" no_merge_agent
check "TC-011 nothing committed, the tree clean, no merge in progress" nothing_committed
check "TC-011 the count is still 2" count_is 2
check "TC-011 the merge request was never sent" no_event 'merge .*'

echo "a conflict-free update at count 2 goes on and keeps the count (TC-012)"
new_case
STATE_EXTRA='{"conflict_resolutions": 2}'
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
run_factory
check "TC-012 the branch is updated and merged" bash -c 'git merge-base --is-ancestor "$1" "$2"' _ "$MAIN_HEAD" "$(merged_head || echo none)"
check "TC-012 the run ends at done" was_merged
check "TC-012 the count is still 2" count_is 2

# ==== conflicts the factory may not resolve ====
echo "a locked test file changed by both sides stops, naming it as a locked test (TC-013)"
new_case
on_main "ancestor" tests/cart.test.sh '# cart\n# RATE_CASE=1\n'
STATE_EXTRA='{"conflict_resolutions": 1}'
ready_change tests/cart.test.sh '# cart\n# RATE_CASE=2\n' src/cart.txt 'cart\n'
on_main "main changes the case" tests/cart.test.sh '# cart\n# RATE_CASE=3\n'
run_factory
check "TC-013 the run stops with merge-conflict" stopped_with merge-conflict
check "TC-013 the comment states the kind: locked test" stop_says "locked test"
check "TC-013 the comment names tests/cart.test.sh" stop_says tests/cart.test.sh
check "TC-013 nothing committed, the tree clean, no merge in progress" nothing_committed
check "TC-013 the merge agent was never called" no_merge_agent
check "TC-013 the count is still 1" count_is 1

echo "a locked test file deleted by main and changed by the change stops as a locked test (TC-014)"
new_case
on_main "ancestor" tests/cart.test.sh '# cart\n# case A\n'
ready_change tests/cart.test.sh '# cart\n# case A\n# change case\n' src/cart.txt 'cart\n'
on_main "main deletes the test" tests/cart.test.sh -
run_factory
check "TC-014 the run stops with merge-conflict" stopped_with merge-conflict
check "TC-014 the comment states the kind: locked test" stop_says "locked test"
check "TC-014 the comment names tests/cart.test.sh" stop_says tests/cart.test.sh
check "TC-014 nothing committed" nothing_committed

echo "a conflict in a sensitive file stops (TC-015)"
new_case
on_main "ancestor" .github/workflows/ci.yml 'on: push\njobs: a\n'
ready_change .github/workflows/ci.yml 'on: push\njobs: b\n' src/cart.txt 'cart\n'
on_main "main changes CI" .github/workflows/ci.yml 'on: push\njobs: c\n'
run_factory
check "TC-015 the run stops with merge-conflict" stopped_with merge-conflict
check "TC-015 the comment states the kind: sensitive file" stop_says "sensitive file"
check "TC-015 the comment names .github/workflows/ci.yml" stop_says .github/workflows/ci.yml
check "TC-015 the merge agent was not given it" no_merge_agent
check "TC-015 nothing committed" nothing_committed

echo "markers left by the merge agent stop the run (TC-016)"
for mode in mergemarkers mergenoop; do
  new_case
  on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
  ready_change src/cart.txt 'top\nitem=change\nend\n'
  on_main "main changes the cart line" src/cart.txt 'top\nitem=main\nend\n'
  MODE=$mode
  run_factory
  check "TC-016 $mode: the run stops with merge-conflict" stopped_with merge-conflict
  check "TC-016 $mode: the comment states the kind: markers left" stop_says "markers left"
  check "TC-016 $mode: the comment names src/cart.txt" stop_says src/cart.txt
  check "TC-016 $mode: nothing committed, the tree clean, no merge in progress" nothing_committed
  check "TC-016 $mode: the count is unchanged" count_is 0
done

# ==== the base side of a contradictory block ====
echo "a contradictory block keeps the base side and is flagged (TC-017)"
new_case
on_main "ancestor" src/cart.txt 'RATE=8\nx1\nx2\nx3\nx4\nx5\nITEMS=a\n'
ready_change src/cart.txt 'RATE=10\nx1\nx2\nx3\nx4\nx5\nITEMS=a b\n'
on_main "main raises the rate" src/cart.txt 'RATE=12\nx1\nx2\nx3\nx4\nx5\nITEMS=a c\n'
REASON="the change sets RATE=10 and the base sets RATE=12, they contradict"
run_factory
M=$(merged_head)
record_in_change() { # a file of the change folder at the merged head names src/cart.txt, the block and the reason
  local f; for f in $(git ls-tree -r --name-only "$M" -- "$C"); do
    git show "$M:$f" | grep -qF src/cart.txt && git show "$M:$f" | grep -qF "the RATE= line" && git show "$M:$f" | grep -qF "$REASON" && return 0
  done; return 1
}
check "TC-017 src/cart.txt holds RATE=12" bash -c 'git show "$1:src/cart.txt" | grep -qx RATE=12' _ "${M:-none}"
check "TC-017 and not RATE=10" bash -c 'git show "$1:src/cart.txt" >/dev/null && ! git show "$1:src/cart.txt" | grep -qx RATE=10' _ "${M:-none}"
check "TC-017 the other block keeps both sides" bash -c 'git show "$1:src/cart.txt" | grep -qx "ITEMS=a b" && git show "$1:src/cart.txt" | grep -qx "ITEMS=a c"' _ "${M:-none}"
check "TC-017 the change folder holds a record naming src/cart.txt, the block and the reason" record_in_change
check "TC-017 the issue comment flags src/cart.txt with the reason" test "$(issue_resolution_comments src/cart.txt "$REASON")" = 1
check "TC-017 the pull request comment flags src/cart.txt with the reason" test "$(pr_resolution_comments src/cart.txt "$REASON")" = 1
check "TC-017 only the contradictory block is flagged" \
  bash -c '[ "$(jq -r ".[] | select(contains(\"src/cart.txt\"))" <<<"$1" | grep -c "contradict")" = 1 ]' _ "$(plain_comments)"
check "TC-017 the run goes on: a review round, then the merge" before_event review 'merge new ok'
check "TC-017 the run ends at done" was_merged

# ==== no review round left ====
echo "no review round left: the update is pushed, the run stops, the next run reviews and merges (TC-018)"
new_case
on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
STATE_EXTRA='{"round": 3}'
ready_change src/cart.txt 'top\nitem=change\nend\n'
on_main "main changes the cart line" src/cart.txt 'top\nitem=main\nend\n'
run_factory
check "TC-018 first run: the update is pushed to origin" git merge-base --is-ancestor "$MAIN_HEAD" "origin/$BR"
check "TC-018 first run: the run stops with too many rounds" stopped_with max-rounds
check "TC-018 first run: labelled factory:needs-input" labelled factory:needs-input
check "TC-018 first run: the merge request was never sent" no_event 'merge .*'
check "TC-018 first run: no review ran" no_event review
run_factory
check "TC-018 second run: a review round ran" test "$(event_count review)" = 1
check "TC-018 second run: then the merge" before_event review 'merge new ok'
check "TC-018 second run: the review started a new series (series_start 3, round 4)" \
  bash -c '[ "$(jq -c "[.round, .series_start]" <<<"$1")" = "[4,3]" ]' _ "$(state)"
check "TC-018 second run: the run ends at done" was_merged

echo "no review round without agent-resolved files (TC-019)"
new_case
on_main "ancestor" tests/cart.test.sh '# cart\n# case A\n'
ready_change tests/cart.test.sh '# cart\n# case A\n# change case\n' src/cart.txt 'cart\n'
on_main "main adds a case" tests/cart.test.sh '# cart\n# case A\n# main case\n'
run_factory
M=$(merged_head)
check "TC-019 both sides kept, the change's line first" file_is "${M:-none}" tests/cart.test.sh '# cart\n# case A\n# change case\n# main case\n'
check "TC-019 the merge agent was never called" no_merge_agent
check "TC-019 no review stage ran" no_event review
check "TC-019 the count is 1" count_is 1
check "TC-019 the pull request is merged" was_merged

# ==== the count across runs ====
echo "the count survives resumed and relaunched runs (TC-021)"
new_case
on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
STATE_EXTRA='{"round": 3}'
ready_change src/cart.txt 'top\nitem=change\nend\n'
on_main "main changes the cart line" src/cart.txt 'top\nitem=main1\nend\n'
run_factory   # the first conflict is resolved, then the run stops: no review round left
check "TC-021 first run: stopped after the update" stopped_with max-rounds
check "TC-021 the state shows count 1 before the second update" bash -c '[ "$(jq -r ".conflict_resolutions // 0" <<<"$1")" = 1 ]' _ "$(origin_state)"
on_main "main changes the cart line again" src/cart.txt 'top\nitem=main2\nend\n'
check "TC-021 set-up: the branch conflicts with main again" conflicts_with_main
echo "GraphQL: Protected branch rules not satisfied: At least 1 approving review is required" >"$PCDIR/merge-fail"
run_factory   # relaunched: the review round, then a second conflicting update, then a refused merge
check "TC-021 second run: the merge agent ran a second time" test "$(merge_calls | wc -l)" = 2
check "TC-021 the state shows count 2 after the second update" count_is 2
rm -f "$PCDIR/merge-fail"
on_main "main changes the cart line a third time" src/cart.txt 'top\nitem=main3\nend\n'
check "TC-021 set-up: the branch conflicts with main a third time" conflicts_with_main
run_factory
check "TC-021 third conflict: the run stops with merge-conflict" stopped_with merge-conflict
check "TC-021 third conflict: the merge agent was not called again" test "$(merge_calls | wc -l)" = 2
check "TC-021 third conflict: the count is still 2" count_is 2

# ==== #225: one review round after a suite failure that follows an update (FR-MERGEUPDATE-019) ====
# The whole change's events, across every run of the case, and the counts read from them.
all_event_count() { grep -cxE -- "$1" "$PCDIR/events" || true; }
# events_after_first <regex>: the events of the whole case after the first one that matches, one per line
events_after_first() { awk -v r="^($1)\$" 'f; !f && $0 ~ r {f = 1}' "$PCDIR/events"; }
round_is() { [ "$(state | jq -r .round)" = "$1" ]; }
# conflicted_suite_failure: a ready change whose branch conflicts with main in src/cart.txt, round 0, and a suite that
# fails once, right after the update.
conflicted_suite_failure() {
  new_case
  on_main "ancestor" src/cart.txt 'top\nitem=0\nend\n'
  STATE_EXTRA='{"round": 0}'
  ready_change src/cart.txt 'top\nitem=change\nend\n'
  on_main "main changes the cart line" src/cart.txt 'top\nitem=main\nend\n'
  touch "$PCDIR/suite-fail"
}

echo "a suite failure after an agent-resolved update gives one review round only (TC-025)"
conflicted_suite_failure
check "TC-025 set-up: the branch conflicts with main" conflicts_with_main
run_factory
B=$(commit_at_first implement || true)
check "TC-025 the merge agent resolved src/cart.txt" test "$(merge_calls)" = src/cart.txt
check "TC-025 the first implement received the suite output as blocking findings" \
  bash -c 'git show "$1:$2/blocking.md" | grep -qF "FAIL cart totals"' _ "${B:-none}" "$C"
check "TC-025 exactly 1 review stage ran in the whole run" test "$(all_event_count review)" = 1
check "TC-025 the review round ran after the suite failure (the one after implement)" before_event suite review
check "TC-025 the state's round is 1" round_is 1
check "TC-025 after the review round and its triage, the run went straight to the checks and the merge request" \
  test "$(events_after_first review)" = "$(printf 'checks new pass\nmerge new ok')"
check "TC-025 the triage of the review round ran before the merge request" \
  bash -c 'git log --format=%s "$1" | grep -qF "triage round 1"' _ "$BR"
check "TC-025 the conflict resolution count is 1" count_is 1
check "TC-025 the pull request is merged" was_merged

echo "a relaunch between the triage and the merge keeps the review already done (TC-025)"
conflicted_suite_failure
run_factory --until triage
check "TC-025 relaunch: the first run ended after the triage, at the merge stage" stage_is merge
check "TC-025 relaunch: the first run was not merged" no_event 'merge .*'
run_factory
check "TC-025 relaunch: the second run ran no review stage" no_event review
check "TC-025 relaunch: exactly 1 review stage ran across both runs" test "$(all_event_count review)" = 1
check "TC-025 relaunch: the state's round is 1" round_is 1
check "TC-025 relaunch: the second run went straight to the checks and the merge request" \
  events_are 'checks new pass\nmerge new ok'
check "TC-025 relaunch: the pull request is merged" was_merged

echo "the redundant round no longer stops the run at the round limit (TC-026)"
conflicted_suite_failure
FACTORY_MAX_ROUNDS=1 run_factory
check "TC-026 no stop with too many rounds" nope stopped_with max-rounds
check "TC-026 not labelled factory:needs-input" nope labelled factory:needs-input
check "TC-026 1 review round counted" test "$(all_event_count review)" = 1
check "TC-026 the state's round is 1" round_is 1
check "TC-026 the pull request is merged" was_merged

echo "a later update with agent-resolved files requires its own review round (TC-027)"
conflicted_suite_failure
run_factory --until triage
check "TC-027 set-up: the first run ended after the triage, at the merge stage" stage_is merge
check "TC-027 set-up: one review round so far" test "$(all_event_count review)" = 1
on_main "main changes the cart line again" src/cart.txt 'top\nitem=main2\nend\n'
check "TC-027 set-up: the branch conflicts with main again" conflicts_with_main
run_factory
check "TC-027 the merge agent ran a second time" test "$(merge_calls | wc -l)" = 2
check "TC-027 the conflict resolution count is 2" count_is 2
check "TC-027 a review round ran on the second update" test "$(event_count review)" = 1
check "TC-027 2 review stages ran in the whole run" test "$(all_event_count review)" = 2
check "TC-027 the state's round is 2" round_is 2
check "TC-027 the review round ran before the merge request" before_event review 'merge new ok'
check "TC-027 the pull request is merged" was_merged

echo "a suite failure after an update without agent-resolved files runs only the implement round's review (TC-028)"
new_case
STATE_EXTRA='{"round": 0}'
ready_change src/cart.txt 'cart\n'
on_main "main adds another document" docs/other.txt 'other\n'
touch "$PCDIR/suite-fail"
run_factory
check "TC-028 the merge agent was never called" no_merge_agent
check "TC-028 exactly 1 review stage ran" test "$(all_event_count review)" = 1
check "TC-028 the state's round is 1" round_is 1
check "TC-028 no review at the merge stage: after the review round, the checks and the merge request only" \
  test "$(events_after_first review)" = "$(printf 'checks new pass\nmerge new ok')"
check "TC-028 the conflict resolution count is 0" count_is 0
check "TC-028 the pull request is merged" was_merged

cd "$ROOT"
printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
