#!/usr/bin/env bash
# The stages of a run in the GitHub Actions job summary, and their durations in the progress comment (#88); the before
# hook kept out of a stage's first-attempt duration (#140, cases TC-001 to TC-006 and TC-008 of its catalogue).
# Offline: stub `gh` (it keeps each issue's comments) and `claude`, a bare repository as the origin, `factory run` for
# real. The clock is a file (FACTORY_CLOCK) that the stubs advance by fixed times, so every expected duration is a
# literal. "Summary" is the file GITHUB_STEP_SUMMARY names; "comment" is the issue's progress comment.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME
# These tests choose GitHub Actions or not per run; the runner of the tests may be GitHub Actions itself.
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY FACTORY_CLOCK

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=${RS_WORK:-$(mktemp -d)}; mkdir -p "$WORK"
[ -n "${RS_WORK:-}" ] || trap 'rm -rf "$WORK"' EXIT
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
nope() { ! "$@"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export FACTORY_CHECKS_GRACE=0 FACTORY_CHECKS_POLL=0
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# A progress comment: first line the factory marker, second line the progress marker.
# shellcheck disable=SC2089,SC2090 # a jq expression, used as such
ISPROG='(.body | split("\n") | (.[0] == "<!-- agent-factory -->") and ((.[1] // "") | startswith("<!-- factory-progress ")))'
# shellcheck disable=SC2090
export ISPROG

# ---- stubs ----
BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; PCDIR=$WORK/pc; mkdir -p "$PCDIR"; export GHLOG PCDIR
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
# tick <seconds>: advances the clock file FACTORY_CLOCK (a value that is not a number starts again at 1800000000).
cat >"$BIN/tick" <<'EOF'
#!/usr/bin/env bash
[ -n "${FACTORY_CLOCK:-}" ] && [ -n "${1:-}" ] || exit 0
c=$(cat "$FACTORY_CLOCK" 2>/dev/null || true)
[[ $c =~ ^[0-9]+$ ]] || c=1800000000
echo $((c + $1)) >"$FACTORY_CLOCK"
EOF
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
# Stub gh. Each issue's comments are in $PCDIR/comments-<issue>.json ([{id, body}]). Every write is recorded in
# $PCDIR/events as "<seq> <create|edit|delete|comment|issue-body> <issue> <id>", its body in $PCDIR/body-<seq>.
# `pr create` takes RS_PR seconds of the clock, `pr merge` RS_MERGE seconds.
echo "gh $*" >>"$GHLOG"
P=$PCDIR
store() { printf '%s/comments-%s.json' "$P" "$1"; }
next() { local f="$P/$1" n; n=$(cat "$f" 2>/dev/null || echo "$2"); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
record() { local s; s=$(next seq 0); echo "$s $1 $2 $3" >>"$P/events"; printf '%s' "$4" >"$P/body-$s"; }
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
issue_body() { cat "$P/issue-body-$1" 2>/dev/null || echo "As a shopper I want to add items."; }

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
  if [[ $path =~ issues/([0-9]+)/comments$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$method" = GET ]; then out=$(cat "$(store "$n")" 2>/dev/null || echo '[]')
    else
      id=$(add "$n" "$body"); record create "$n" "$id" "$body"
      out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}')
    fi
  elif [[ $path =~ issues/comments/([0-9]+)$ ]]; then
    id=${BASH_REMATCH[1]}
    if ! n=$(issue_of_comment "$id"); then echo '{"message":"Not Found"}'; echo "HTTP 404: Not Found" >&2; exit 1; fi
    f=$(store "$n")
    case $method in
      PATCH|POST|PUT)
        jq --argjson id "$id" --arg b "$body" 'map(if .id == $id then .body = $b else . end)' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
        record edit "$n" "$id" "$body"
        out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}') ;;
      DELETE) jq --argjson id "$id" 'map(select(.id != $id))' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; record delete "$n" "$id" ""; out='' ;;
      *) out=$(jq -c --argjson id "$id" '.[] | select(.id == $id)' "$f") ;;
    esac
  elif [[ $path =~ actions/jobs/[0-9]+/logs$ ]]; then out='2026-11-28T10:00:01.0000000Z src/cart.txt:1: trailing whitespace'
  elif [[ $path =~ issues/[0-9]+/sub_issues ]]; then if [ "$method" = GET ]; then out='[]'; fi
  elif [[ $path =~ issues/[0-9]+/parent$ ]]; then exit 1
  elif [[ $path =~ issues/([0-9]+)$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$has_body" = 1 ]; then printf '%s' "$body" >"$P/issue-body-$n"; record issue-body "$n" "-" "$body"; fi
    out=$(jq -cn --argjson n "$n" '{id: 900, number: $n}')
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; elif [ -n "$out" ]; then printf '%s\n' "$out"; fi
  exit 0
fi

case "$1 $2" in
  "repo view") if [[ " $* " == *visibility* ]]; then echo "owner/repo PUBLIC"; else echo owner/repo; fi ;;
  "secret list") printf 'FACTORY_TOKEN\nCLAUDE_CODE_OAUTH_TOKEN\n' ;;
  "issue view")
    n=$3
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      jq -cn --argjson n "$n" --arg b "$(issue_body "$n")" '{number: $n, title: "Add items to the cart", body: $b, author: {login: "owner"}, comments: []}'
    elif [[ " $* " == *" body,author "* ]]; then jq -cn --arg b "$(issue_body "$n")" '{body: $b, author: {login: "owner"}}'
    elif [[ " $* " == *" title "* ]]; then echo "Add items to the cart"
    elif [[ " $* " == *" state "* ]]; then echo OPEN
    elif [[ " $* " == *" labels "* ]]; then cat "$P/labels-$n" 2>/dev/null || true; fi ;;
  "issue comment")
    n=$3; body=""; shift 3
    while [ $# -gt 0 ]; do case $1 in --body-file) if [ "$2" = - ]; then body=$(cat); else body=$(cat "$2"); fi; shift ;; --body|-b) body=$2; shift ;; esac; shift; done
    id=$(add "$n" "$body"); record comment "$n" "$id" "$body" ;;
  "issue create") n=$(next issue-number 200); echo "https://github.com/owner/repo/issues/$n" ;;
  "issue edit") cat >/dev/null 2>&1 || true ;;
  "pr list"|"issue list"|"issue close"|"label create") ;;
  "pr create") tick "${RS_PR:-}"; echo "https://github.com/owner/repo/pull/12" ;;
  "pr view") echo OPEN ;;
  "pr checks") echo '[{"name":"lint","bucket":"pass","link":""}]' ;;
  "pr merge") tick "${RS_MERGE:-}" ;;
  "pr comment") cat >/dev/null 2>&1 || true ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent: finds its stage in the prompt, takes its time on the clock, and writes what the stage produces.
# Before it works, it keeps the issue's progress comment as it is then: $PCDIR/snap/<issue>-<stage>-<k>.
# RS_SECS (words <stage>=<s> or <stage>.<k>=<s>, k counting that stage's agents on the issue): the seconds each takes.
# RS_REVIEW=<s>: the two reviewers run side by side, each ending <s> seconds after the first one started.
# RS_MODE (words) shapes its runs:
#   questions blocked speclimit specfail   the spec stage asks, reports a block, hits the usage limit, writes nothing
#   testsretry testsfail                   the test author writes no test the first time, or never
#   implfail implcrash implimit rounds     the developer never passes, crashes, hits the usage limit the first
#                                          time, or fails its first attempt each time the stage runs (and the first
#                                          triage blocks)
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
out=$(sed -n 's/^- Write your \(findings\|decisions\|report\|summary\) to \(.*\)$/\2/p' <<<"$prompt" | head -1)
issue=$(grep -oE 'issue-[0-9]+' <<<"$change" | head -1); issue=${issue#issue-}
comments=$PCDIR/comments-$issue.json
has() { [[ " ${RS_MODE:-} " == *" $1 "* ]]; }
count() { local f="$PCDIR/count-$issue-$1" n; n=$(cat "$f" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
snap() { local k; mkdir -p "$PCDIR/snap"; k=$(count "snap-$1"); jq -r "[.[] | select($ISPROG)] | last | .body // \"\"" "$comments" >"$PCDIR/snap/$issue-$1-$k" 2>/dev/null || true; }
secs() { local w v=0; for w in ${RS_SECS:-}; do case $w in "$1.$2="*) echo "${w#*=}"; return ;; "$1="*) v=${w#*=} ;; esac; done; echo "$v"; }
# work <stage>: the agent's time on the clock; prints k, the number of this stage's agents on the issue so far
work() { local k; k=$(count "$1"); tick "$(secs "$1" "$k")"; echo "$k"; }
review_time() {
  [ -n "${RS_REVIEW:-}" ] || return 0
  local base="$PCDIR/review-base-$issue"
  if mkdir "$base.lock" 2>/dev/null; then cat "$FACTORY_CLOCK" >"$base.tmp"; mv "$base.tmp" "$base"; fi
  while [ ! -s "$base" ]; do sleep 0.05; done
  echo $(($(cat "$base") + RS_REVIEW)) >"$FACTORY_CLOCK"
}
limit() { echo "You've hit your session limit · resets 11:10pm (UTC)"; exit 1; }
case "$prompt" in
  *"## Functional specifier"*)
    snap spec; work spec >/dev/null
    if has speclimit; then limit; fi
    if has blocked; then printf 'Category: dependency\nThe cart needs decimal.js 10, which is not in the repository.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    if ! has specfail; then
      mkdir -p docs/specifications/cart
      printf '# Cart\n\n| FR-CART-001 | The shopper adds an item; the cart shows it. |\n' >docs/specifications/cart/functional.md
      echo "**Cart**: the items a shopper chose." >docs/GLOSSARY.md
      if has questions; then printf '1. Which currency does the cart show?\n' >"$change/questions.md"; else rm -f "$change/questions.md"; fi
    fi ;;
  *"## Use-case writer"*)
    snap usecases; work usecases >/dev/null
    mkdir -p docs/use-cases/cart; echo "UC-CART-001 covers FR-CART-001" >docs/use-cases/cart/UC-CART-001-add.md ;;
  *"## Test designer"*)
    snap testcases; work testcases >/dev/null
    printf '| TC-001 | FR-CART-001 | unit | Given an empty cart, When add, Then 1 item |\n' >"$change/testcases.md" ;;
  *"## Technical specifier"*)
    snap techspec; work techspec >/dev/null
    mkdir -p docs/specifications/cart; echo "technical" >docs/specifications/cart/technical.md ;;
  *"## Test author"*)
    snap tests; k=$(work tests)
    if ! has testsfail && ! { has testsretry && [ "$k" = 1 ]; }; then
      printf '# TC-001 the cart shows the added item\ngrep -q implemented src/cart.txt\n' >src/cart.test.sh
    fi ;;
  *"## Developer"*)
    snap implement; k=$(work implement)
    if has implcrash; then echo "the agent crashed"; exit 1; fi
    if has implimit && [ "$k" = 1 ]; then limit; fi
    if has implfail || { has rounds && [ $((k % 2)) = 1 ]; }; then echo broken >src/cart.txt; else echo implemented >src/cart.txt; fi ;;
  *"spec axis"*) review_time; echo '[]' >"$out" ;;
  *"standards axis"*) review_time; echo '[{"file":"src/cart.txt","line":1,"category":"nit","body":"name it better"}]' >"$out" ;;
  *"## Review triage"*)
    snap triage
    review=$(sed -n 's/^- Review to triage: //p' <<<"$prompt" | head -1)
    if has rounds && [ "$(count triage)" = 1 ]; then
      jq '[.[] | {id, blocking: true, fix: "code", reason: "the name hides what it holds"}]' "$review" >"$out"
    else
      jq '[.[] | {id, blocking: false, reason: "style", followup: "note", title: "", todo: "rename it"}]' "$review" >"$out"
    fi ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude" "$BIN/tick"
export PATH="$BIN:$PATH"

# ---- repository ----
git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/src"; cd "$R"
G init -q -b main; echo base >src/base.txt
G add -A; G commit -q -m init
G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
project_tests() { local t; for t in src/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done; }
EOF
mkdir -p .factory/local
cat >.factory/local/hooks.sh <<'EOF'
# RS_HOOKFAIL: a command of the factory's own process fails inside the tests stage (set -e ends the run).
# RS_HOOKSECS=<s>: the hook prints BEFORE-HOOK-OUTPUT and takes <s> seconds on the clock (#140).
# RS_NOHOOK: the project declares no hook_before_tests at all.
if [ -z "${RS_NOHOOK:-}" ]; then
  hook_before_tests() {
    if [ -n "${RS_HOOKSECS:-}" ]; then echo BEFORE-HOOK-OUTPUT; tick "$RS_HOOKSECS"; fi
    [ -z "${RS_HOOKFAIL:-}" ] || false
  }
fi
EOF
G add -A; G commit -q -m factory; G push -q origin main

# ---- helpers: runs ----
# run_factory <issue> <true|-> [factory arguments]: true runs as GitHub Actions run $RUN_ID of owner/repo, - locally.
# MODE, SECS go to the stub agent, EXTRA_ENV to the run. STEP_SUMMARY: empty, a new summary file per run (its path in
# SUMMARY); "-", GITHUB_STEP_SUMMARY unset; else that path. The clock is $WORK/clock-<issue>, kept across the issue's
# runs. The log is in LOG, the exit status in RC.
MODE="" SECS="" EXTRA_ENV=() STEP_SUMMARY="" SUMMARY="" RC=0 LOG="" RUN_ID=4242
run_factory() {
  local n=$1 gha=$2 clock; shift 2
  clock=$WORK/clock-$n; [ -e "$clock" ] || echo 1800000000 >"$clock"
  local -a env=(RS_MODE="$MODE" RS_SECS="$SECS" FACTORY_CLOCK="$clock" FACTORY_LOG_DIR="$WORK/logs/$n" FACTORY_SECURITY=0)
  SUMMARY=""
  if [ "$gha" != - ]; then
    env+=(GITHUB_ACTIONS="$gha" GITHUB_RUN_ID="$RUN_ID" GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=owner/repo)
    case $STEP_SUMMARY in
      "") SUMMARY=$WORK/summary-$n.md; [ ! -e "$SUMMARY" ] || SUMMARY=$WORK/summary-$n-$RANDOM.md; : >"$SUMMARY"; env+=(GITHUB_STEP_SUMMARY="$SUMMARY") ;;
      -) ;;
      *) SUMMARY=$STEP_SUMMARY; env+=(GITHUB_STEP_SUMMARY="$SUMMARY") ;;
    esac
  fi
  env+=(${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"})
  LOG=$WORK/run-$n.log; [ ! -e "$LOG" ] || LOG=$WORK/run-$n-$RANDOM.log
  RC=0
  env -u GITHUB_ACTIONS -u GITHUB_RUN_ID -u GITHUB_STEP_SUMMARY "${env[@]}" .factory/core/bin/factory run "$n" "$@" >"$LOG" 2>&1 </dev/null || RC=$?
  # A run that stops mid-stage leaves its work uncommitted: the next one starts clean.
  git reset -q --hard; git clean -fdq
}
# prepare <issue> <stage>: the work branch of a change whose test cases are written, left at that stage
prepare() {
  local n=$1 C="docs/changes/2026-12-01-1200-issue-$1-add-items-to-the-cart"
  G switch -q -c "ai-dev/issue-$n" main
  mkdir -p "$C"
  printf '{"issue": %s, "stage": "%s", "round": 0, "series_start": 0, "pr": ""}\n' "$n" "$2" >"$C/state.json"
  printf '| TC-001 | FR-CART-001 | unit | Given an empty cart, When add, Then 1 item |\n' >"$C/testcases.md"
  G add -A; G commit -q -m "state of #$n"; G push -q origin "ai-dev/issue-$n"; G switch -q main; G branch -q -D "ai-dev/issue-$n"
}
# state_stage <issue>: the stage recorded on the work branch
state_stage() {
  local b="origin/ai-dev/issue-$1"
  git fetch -q origin
  git show "$b:$(git ls-tree -r --name-only "$b" | grep -m1 "issue-$1-.*/state.json")" | jq -r .stage
}

# ---- helpers: the summary ----
# cells: the table lines of stdin, one per line, their cells separated by tabs, trimmed
cells() {
  grep -E '^\|' | sed -E 's/^\|//; s/\|[[:space:]]*$//' |
    awk -F'|' '{for (i = 1; i <= NF; i++) {gsub(/^[ \t]+|[ \t]+$/, "", $i); printf "%s%s", $i, (i < NF ? "\t" : "\n")}}' || true
}
# body_cells <file>: the cells of the table's rows (not its header nor its separator)
body_cells() { cells <"$1" 2>/dev/null | awk -F'\t' 'NR > 1 && $1 !~ /^:?-+:?$/' || true; }
header_of() { cells <"$1" 2>/dev/null | head -1; }
# rows <file>: one line per row, "<stage> · <attempt> · <round> · <result> · <duration>"
rows() { body_cells "$1" | awk -F'\t' '{print $1 " · " $2 " · " $3 " · " $4 " · " $5}'; }
rows_are() { local f=$1; shift; [ "$(rows "$f")" = "$(printf '%s\n' "$@")" ]; }
has_row() { rows "$1" | grep -qxF -- "$2"; }
row_count() { rows "$1" | grep -c . || true; }
stages_of_rows() { rows "$1" | awk -F' · ' '{print $1}'; }
log_cells() { body_cells "$1" | awk -F'\t' '{print $6}'; }
# result_of <file> <stage> <attempt>: the Result cell of that row
result_of() { body_cells "$1" | awk -F'\t' -v s="$2" -v a="$3" '$1 == s && $2 == a {print $4; exit}'; }
heading_is() { grep -qxE "#+ Stages of #$2" "$1"; }
# links_ok <file> <run id>: every row's Log cell is one Markdown link into that run, and no two rows share a target
links_ok() {
  local cells n; cells=$(log_cells "$1"); n=$(grep -c . <<<"$cells" || true)
  [ "$n" -ge 2 ] || return 1
  ! grep -vqE "^\[[^]]+\]\(https://github\.com/owner/repo/actions/runs/$2([^0-9)][^)]*)?\)$" <<<"$cells" || return 1
  [ "$(sed -E 's/^\[[^]]+\]\(([^)]*)\)$/\1/' <<<"$cells" | sort -u | grep -c .)" = "$n" ]
}
# rows_match_groups <file> <log>: the rows' stage, attempt and round are the log's groups, one for one, in order
row_keys() { rows "$1" | awk -F' · ' '{print $1 " · " $2 " · " $3}'; }
group_keys() { sed -n 's/^::group:://p' "$1" | sed -E 's/ · attempt / · /; s/ · round / · /'; }
rows_match_groups() { local r; r=$(row_keys "$1"); [ -n "$r" ] && [ "$r" = "$(group_keys "$2")" ]; }
# summary_failure_lines <log>: the log lines saying the summary could not be written
summary_failure_lines() { grep -ciE 'summary.*could not|could not.*summary' "$1" || true; }

# ---- helpers: the progress comment ----
comments() { cat "$PCDIR/comments-$1.json" 2>/dev/null || echo '[]'; }
progress() { comments "$1" | jq -r "[.[] | select($ISPROG)] | last | .body // \"\""; }
stop_body() { comments "$1" | jq -r '[.[] | select(.body | split("\n") | .[1] // "" | startswith("<!-- factory-stop "))] | last | .body // ""'; }
snap() { cat "$PCDIR/snap/$1-$2-$3" 2>/dev/null || true; }
events() { awk -v n="$1" -v t="${2:-}" '$3 == n && (t == "" || $2 == t)' "$PCDIR/events" 2>/dev/null || true; }
# stage lines of a body, as the owner reads them: trailing whitespace, HTML comments and links removed
stage_lines() { printf '%s\n' "$1" | sed 's/[[:space:]]*$//' | grep -v '^<!--' | sed -E 's/\[([a-z]+)\]\([^)]*\)/\1/g' | grep -E '^(⬜|🔄|✅|❌|⏸|~~)' || true; }
stage_of() { sed -E 's/^(⬜|🔄|✅|❌|⏸) +//; s/^\*\*//; s/^~~([a-z]+)~~.*/\1/; s/^([a-z]+).*/\1/'; }
# line_of <body> <stage>: the stage's last line
line_of() {
  local l found=""
  while IFS= read -r l; do [ "$(stage_of <<<"$l")" != "$2" ] || found=$l; done < <(stage_lines "$1")
  [ -n "$found" ] && printf '%s\n' "$found"
}
line_is() { [ "$(line_of "$1" "$2")" = "$3" ]; }
# reason_of <body> <stage>: the failure text of a ❌ line, after the name and its duration
reason_of() { line_of "$1" "$2" | sed -E 's/^❌ [a-z]+( \([^)]*\))? //'; }
# no_duration_on <body> <prefix regex>: there are such lines, and none holds a duration in parentheses
no_duration_on() { local l; l=$(stage_lines "$1" | grep -E -- "$2" || true); [ -n "$l" ] && ! grep -q '(' <<<"$l"; }
# every_passed_tests_body <issue> <line>: each recorded body (create or edit) whose tests line is ✅ reads exactly
# <line> there, and there is one at least
every_passed_tests_body() {
  local s l n=0
  for s in $(events "$1" | awk '$2 == "create" || $2 == "edit" {print $1}'); do
    l=$(line_of "$(cat "$PCDIR/body-$s")" tests || true)
    case $l in "✅ "*) n=$((n + 1)); [ "$l" = "$2" ] || return 1 ;; esac
  done
  [ "$n" -gt 0 ]
}
# normalized <issue>: stdin without what differs between two issues (the number, dates, commit ids)
normalized() { sed -E "s/\b$1\b/N/g; s/[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{4}/DATE/g; s/\b[0-9a-f]{7,40}\b/HASH/g"; }
labels_of() { grep -E "^gh issue edit $1 " "$GHLOG" | normalized "$1" || true; }
same() { [ "$1" = "$2" ]; }
nonempty_same() { [ -n "$1" ] && [ "$1" = "$2" ]; }

# ---- unit: the duration format ----
echo "the duration format"
fmt() { ( set +eu; source "$ROOT/core/bin/lib.sh"; source "$ROOT/core/bin/progress.sh"; format_duration "$1" ) 2>/dev/null || true; }
for pair in 0=0s 45=45s 59=59s 60=1m 119=1m 720=12m 3599=59m 3600='1h 00m' 3900='1h 05m' 3660='1h 01m' 36000='10h 00m'; do
  check "TC-008 ${pair%%=*} seconds read ${pair#*=}" same "$(fmt "${pair%%=*}")" "${pair#*=}"
done

# ---- integration ----
echo "tests (4 min) passes, implement (12 min) fails its gate (GitHub Actions run 4242)"
ISSUE_GATE=$(fresh_issue)
prepare "$ISSUE_GATE" tests
MODE=implfail; SECS="tests=240 implement=720"; EXTRA_ENV=(FACTORY_MAX_ATTEMPTS=1); STEP_SUMMARY=""; RUN_ID=4242
run_factory "$ISSUE_GATE" true; S301=$SUMMARY; RC301=$RC; B301=$(progress "$ISSUE_GATE")
check "TC-001 the summary has the heading Stages of #$ISSUE_GATE" heading_is "$S301" "$ISSUE_GATE"
check "TC-001 the table's columns: Stage, Attempt, Round, Result, Duration, Log, in this order" \
  same "$(header_of "$S301")" "$(printf 'Stage\tAttempt\tRound\tResult\tDuration\tLog')"
check "TC-001 exactly two rows: tests ✅ 4m, then implement ❌ gate failed 12m" rows_are "$S301" \
  'tests · 1 · 1 · ✅ · 4m' 'implement · 1 · 1 · ❌ gate failed · 12m'
check "TC-001 the stages not reached (review, pr, merge) have no row" nope grep -qE '^\| *(pr|review|merge) ' "$S301"
check "TC-010 each row's Log cell links into run 4242 of owner/repo, each to its own target" links_ok "$S301" 4242
check "TC-018 the comment reads ✅ tests (4m)" line_is "$B301" tests '✅ tests (4m)'
check "TC-018 the comment reads ❌ implement (12m) gate failed" line_is "$B301" implement '❌ implement (12m) gate failed'
check "TC-024 the update sent when tests ends already holds its duration, and every later one keeps it" \
  every_passed_tests_body "$ISSUE_GATE" '✅ tests (4m)'

echo "the same run locally"
I=$(fresh_issue)
prepare "$I" tests
STEP_SUMMARY=""
run_factory "$I" -; B302=$(progress "$I")
check "TC-014 a local run creates no summary file" nope compgen -G "$WORK/summary-$I*"
check "TC-014 the local comment reads ✅ tests (4m)" line_is "$B302" tests '✅ tests (4m)'
check "TC-014 the local comment reads ❌ implement (12m) gate failed" line_is "$B302" implement '❌ implement (12m) gate failed'
check "TC-023 the stage lines, links aside, are the same in GitHub Actions and locally" \
  nonempty_same "$(stage_lines "$B301")" "$(stage_lines "$B302")"
I=$(fresh_issue)
prepare "$I" tests
EXTRA_ENV=(FACTORY_MAX_ATTEMPTS=1 GITHUB_STEP_SUMMARY="$WORK/local-summary-$I.md")
run_factory "$I" -
check "TC-014 GITHUB_STEP_SUMMARY set without GITHUB_ACTIONS: no file is created" test ! -e "$WORK/local-summary-$I.md"
EXTRA_ENV=()

echo "tests fails its gate once (3 min), then passes (5 min)"
I=$(fresh_issue)
prepare "$I" tests
MODE=testsretry; SECS="tests.1=180 tests.2=300"; EXTRA_ENV=()
run_factory "$I" true --until tests
check "TC-002 two rows: tests 1 ❌ gate failed 3m, tests 2 ✅ 5m" rows_are "$SUMMARY" \
  'tests · 1 · 1 · ❌ gate failed · 3m' 'tests · 2 · 1 · ✅ · 5m'
check "TC-002 the comment sums both attempts: ✅ tests (8m)" line_is "$(progress "$I")" tests '✅ tests (8m)'

echo "a run in two review rounds, implement failing its first attempt in each"
MODE=rounds; SECS=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true; S=$SUMMARY; L=$LOG
check "TC-003 the run ends without error" same "$RC" 0
check "TC-003 the rows' stage, attempt and round are the log's groups, one for one, in order" rows_match_groups "$S" "$L"
check "TC-003 round 2 has its rows (implement attempt 1 of round 2)" has_row "$S" 'implement · 1 · 2 · ❌ gate failed · 0s'
check "TC-003 the review of round 1, with its two reviewers, is one row" \
  same "$(row_keys "$S" | grep -c '^review · [0-9]* · 1$' || true)" 1

echo "run 5001 stops at implement on a usage limit, run 5002 resumes there"
MODE=implimit; SECS="tests=240"; EXTRA_ENV=(); RUN_ID=5001
I=$(fresh_issue)
run_factory "$I" true
MODE=""; RUN_ID=5002
run_factory "$I" true --until implement; S=$SUMMARY
check "TC-004 the second run's first row is implement" same "$(stages_of_rows "$S" | head -1)" implement
check "TC-004 no row for spec, usecases, testcases, techspec or tests" \
  nope grep -qxE 'spec|usecases|testcases|techspec|tests' <<<"$(stages_of_rows "$S")"
check "TC-004 the comment keeps the first run's duration: ✅ tests (4m)" line_is "$(progress "$I")" tests '✅ tests (4m)'
RUN_ID=4242

echo "spec stops on questions after 2 min"
MODE=questions; SECS="spec=120"; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true
check "TC-005 exactly one row: spec ⏸ 2m" rows_are "$SUMMARY" 'spec · 1 · 1 · ⏸ · 2m'
check "TC-005 the comment reads ⏸ spec (2m)" line_is "$(progress "$I")" spec '⏸ spec (2m)'

echo "one run per failure reason"
SECS=""; EXTRA_ENV=()
MODE=blocked; I=$(fresh_issue); run_factory "$I" true; S=$SUMMARY
check "TC-006 a blocked report: Result ❌ blocked" same "$(result_of "$S" spec 1)" '❌ blocked'
check "TC-006 a blocked report: the same as the comment's stop reason" same "$(result_of "$S" spec 1)" "❌ $(reason_of "$(progress "$I")" spec)"
MODE=speclimit; I=$(fresh_issue); run_factory "$I" true; S=$SUMMARY
check "TC-006 a usage limit: Result ❌ usage limit" same "$(result_of "$S" spec 1)" '❌ usage limit'
check "TC-006 a usage limit: the same as the comment's stop reason" same "$(result_of "$S" spec 1)" "❌ $(reason_of "$(progress "$I")" spec)"
MODE=testsfail; I=$(fresh_issue); run_factory "$I" true; S=$SUMMARY
check "TC-006 the gate failing on the last attempt: Result ❌ gate failed" same "$(result_of "$S" tests 2)" '❌ gate failed'
check "TC-006 the gate failing on the last attempt: the same as the comment's stop reason" \
  same "$(result_of "$S" tests 2)" "❌ $(reason_of "$(progress "$I")" tests)"
check "TC-006 the earlier passed attempts stay ✅" rows_are "$S" 'spec · 1 · 1 · ✅ · 0s' 'usecases · 1 · 1 · ✅ · 0s' \
  'testcases · 1 · 1 · ✅ · 0s' 'techspec · 1 · 1 · ✅ · 0s' 'tests · 1 · 1 · ❌ gate failed · 0s' 'tests · 2 · 1 · ❌ gate failed · 0s'

echo "a run to the merge: pr takes 20 s, merge 65 min, the two reviewers 6 min side by side"
MODE=""; SECS=""; EXTRA_ENV=(RS_PR=20 RS_MERGE=3900 RS_REVIEW=360)
I=$(fresh_issue)
run_factory "$I" true; S=$SUMMARY
check "TC-007 the run ends without error" same "$RC" 0
check "TC-007 pr · 1 · 1 · ✅ · 20s" has_row "$S" 'pr · 1 · 1 · ✅ · 20s'
check "TC-007 merge · 1 · 1 · ✅ · 1h 05m" has_row "$S" 'merge · 1 · 1 · ✅ · 1h 05m'
check "TC-009 review is one row of 6m, not the sum of its reviewers" has_row "$S" 'review · 1 · 1 · ✅ · 6m'
EXTRA_ENV=()

echo "implement crashes after 7 min"
I=$(fresh_issue)
prepare "$I" tests
MODE=implcrash; SECS="implement=420"; EXTRA_ENV=()
run_factory "$I" true; S=$SUMMARY
check "TC-011 the crash ends the run with a non-zero status, as before" test "$RC" != 0
check "TC-011 the summary has its heading" heading_is "$S" "$I"
check "TC-011 the rows: tests ✅, then implement ❌ error 7m" rows_are "$S" 'tests · 1 · 1 · ✅ · 0s' 'implement · 1 · 1 · ❌ error · 7m'

echo "a command of the factory fails inside the tests stage"
ISSUE_HOOKFAIL=$(fresh_issue)
prepare "$ISSUE_HOOKFAIL" tests
MODE=""; SECS=""; EXTRA_ENV=(RS_HOOKFAIL=1)
run_factory "$ISSUE_HOOKFAIL" true; S=$SUMMARY
check "TC-012 the run fails" test "$RC" != 0
# The command that fails is the before hook, whose time is no part of the attempt (#140): its start is unknown.
check "TC-012 the attempt in progress has a row with ❌ error" rows_are "$S" 'tests · 1 · 1 · ❌ error · —'
RC313=$RC; STOP313=$(stop_body "$ISSUE_HOOKFAIL" | normalized "$ISSUE_HOOKFAIL")
EXTRA_ENV=()

echo "a run that stops before any stage (an unknown stage in state.json)"
I=$(fresh_issue)
prepare "$I" nonsense
MODE=""; SECS=""
run_factory "$I" true; S=$SUMMARY
check "TC-013 the run stops as before" test "$RC" != 0
check "TC-013 the summary has the heading Stages of #$I" heading_is "$S" "$I"
check "TC-013 and the line No stage ran in this run." grep -qx 'No stage ran in this run.' "$S"
check "TC-013 and no table" nope grep -q '^|' "$S"

echo "the summary cannot be written"
MODE=""; SECS=""; EXTRA_ENV=()
mkdir -p "$WORK/summary-dir"
ISSUE_UNWRITABLE=$(fresh_issue) ISSUE_WRITABLE=$(fresh_issue)
STEP_SUMMARY=$WORK/summary-dir; run_factory "$ISSUE_UNWRITABLE" true --until techspec; L315=$LOG; RC315=$RC
STEP_SUMMARY=""; run_factory "$ISSUE_WRITABLE" true --until techspec; RC316=$RC
check "TC-015 one log line says the summary could not be written (four rows, one line)" same "$(summary_failure_lines "$L315")" 1
check "TC-015 the exit status is that of the same run with a writable summary" same "$RC315" "$RC316"
check "TC-015 and it is 0" same "$RC315" 0
check "TC-015 the state advances the same way" same "$(state_stage "$ISSUE_UNWRITABLE")" "$(state_stage "$ISSUE_WRITABLE")"
check "TC-015 the labels are those of the same run with a writable summary" nonempty_same "$(labels_of "$ISSUE_UNWRITABLE")" "$(labels_of "$ISSUE_WRITABLE")"
I=$(fresh_issue)
prepare "$I" tests
MODE=implfail; SECS="tests=240 implement=720"; EXTRA_ENV=(FACTORY_MAX_ATTEMPTS=1); STEP_SUMMARY=$WORK/summary-dir
run_factory "$I" true; L317=$LOG; RC317=$RC
check "TC-015 a run that stops: one log line about the summary" same "$(summary_failure_lines "$L317")" 1
check "TC-015 a run that stops: the exit status is unchanged" same "$RC317" "$RC301"
check "TC-015 a run that stops: the stop comment is unchanged" \
  nonempty_same "$(stop_body "$I" | normalized "$I")" "$(stop_body "$ISSUE_GATE" | normalized "$ISSUE_GATE")"
check "TC-015 a run that stops: the labels are unchanged" nonempty_same "$(labels_of "$I")" "$(labels_of "$ISSUE_GATE")"
STEP_SUMMARY=""; EXTRA_ENV=()

echo "GITHUB_STEP_SUMMARY unset in GitHub Actions"
MODE=""; SECS=""; STEP_SUMMARY=-
I=$(fresh_issue)
run_factory "$I" true --until techspec
check "TC-016 the run ends without error" same "$RC" 0
check "TC-016 its stages pass: the state is at tests" same "$(state_stage "$I")" tests
check "TC-016 no line about the summary" same "$(summary_failure_lines "$LOG")" 0
STEP_SUMMARY=""

echo "a comment written before this change, and a start time that cannot be read"
I=$(fresh_issue)
prepare "$I" tests
jq -n '
  def st(n; s; r): {name: n, state: s, attempt: (if s == "passed" then 1 else 0 end), round: (if s == "passed" then 1 else 0 end),
    run: "", url: "", reason: r, detail: ""};
  ({v: 1, sections: [{heading: "Round 1", from: "spec", stages:
    ((["spec", "usecases", "testcases", "techspec"] | map(st(.; "passed"; ""))) + [st("tests"; "pending"; ""), st("implement"; "pending"; ""),
     st("verify"; "skipped"; "no system to verify")] + (["pr", "review", "triage", "merge"] | map(st(.; "pending"; ""))))}]}) as $d
  | [{id: 7001, body: ("<!-- agent-factory -->\n<!-- factory-progress " + ($d | tojson) + " -->\n## Progress of this change\n")}]' \
  >"$PCDIR/comments-$I.json"
echo unknown >"$WORK/clock-$I"
MODE=""; SECS="implement=720"; EXTRA_ENV=()
run_factory "$I" true --until implement; S=$SUMMARY; B=$(progress "$I")
check "TC-017 the attempt started while the clock could not be read shows — as its duration" has_row "$S" 'tests · 1 · 1 · ✅ · —'
check "TC-017 the other rows keep their duration" has_row "$S" 'implement · 1 · 1 · ✅ · 12m'
check "TC-017 the comment's tests line has no duration" line_is "$B" tests '✅ tests'
check "TC-017 the comment's implement line keeps its duration" line_is "$B" implement '✅ implement (12m)'

echo "spec stops on questions after 3 min, then passes in 2 min in a second run (local)"
MODE=questions; SECS="spec.1=180 spec.2=120"; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" -
check "TC-019 after the first run: ⏸ spec (3m)" line_is "$(progress "$I")" spec '⏸ spec (3m)'
MODE=""
run_factory "$I" - --until spec
check "TC-019 while the second run's spec runs, its line has no duration" line_is "$(snap "$I" spec 2)" spec '🔄 **spec** attempt 1 · round 1'
check "TC-019 after the second run: ✅ spec (5m), both runs added" line_is "$(progress "$I")" spec '✅ spec (5m)'

echo "the comment in the middle of a run (local, a small change)"
I=$(fresh_issue)
echo factory:small >"$PCDIR/labels-$I"; MODE=""; SECS="spec=45"; EXTRA_ENV=()
run_factory "$I" - --until testcases; M=$(snap "$I" testcases 1)
check "TC-020 the finished line above shows its duration: ✅ spec (45s)" line_is "$M" spec '✅ spec (45s)'
check "TC-020 the running line has no duration" no_duration_on "$M" '^🔄'
check "TC-020 the running line reads 🔄 **testcases** attempt 1 · round 1" line_is "$M" testcases '🔄 **testcases** attempt 1 · round 1'
check "TC-020 the pending lines have none" no_duration_on "$M" '^⬜'
check "TC-020 the skipped lines have none" no_duration_on "$M" '^~~'

# ---- the before hook is not part of the first attempt (#140) ----
# hook_in_group <log>: the line BEFORE-HOOK-OUTPUT is inside the group tests · attempt 1 · round 1
hook_in_group() {
  awk '$0 == "::group::tests · attempt 1 · round 1" {g = 1; next} g && $0 == "::endgroup::" {exit}
    g && $0 == "BEFORE-HOOK-OUTPUT" {f = 1} END {exit !f}' "$1"
}
hook_runs() { grep -cx 'BEFORE-HOOK-OUTPUT' "$1" || true; }
# no_body_holds <issue> <text>: there are comment bodies sent for the issue, and none holds the text
no_body_holds() {
  local s n=0
  for s in $(events "$1" | awk '$2 == "create" || $2 == "edit" || $2 == "comment" {print $1}'); do
    n=$((n + 1)); ! grep -qF -- "$2" "$PCDIR/body-$s" || return 1
  done
  [ "$n" -gt 0 ]
}
# no_duration_for <body> <stage>: the stage has a line, and it shows no duration
no_duration_for() { local l; l=$(line_of "$1" "$2") && [ -n "$l" ] && ! grep -q '(' <<<"$l"; }

echo "hook_before_tests takes 3 min, then tests takes 4 min and passes"
I=$(fresh_issue)
prepare "$I" tests
MODE=""; SECS="tests=240"; EXTRA_ENV=(RS_HOOKSECS=180)
run_factory "$I" true --until tests; S=$SUMMARY; L=$LOG; B=$(progress "$I")
check "TC-001 the row is tests · 1 · 1 · ✅ · 4m" rows_are "$S" 'tests · 1 · 1 · ✅ · 4m'
check "TC-001 no row shows 7m (the hook's time added)" nope grep -qE '\| *7m *\|' "$S"
check "TC-002 the comment reads ✅ tests (4m)" line_is "$B" tests '✅ tests (4m)'
check "TC-002 no comment body sent during the run holds (7m)" no_body_holds "$I" '(7m)'
check "TC-003 the hook's output is inside the group tests · attempt 1 · round 1" hook_in_group "$L"

echo "with the slow hook, tests fails its gate once (3 min), then passes (5 min)"
I=$(fresh_issue)
prepare "$I" tests
MODE=testsretry; SECS="tests.1=180 tests.2=300"; EXTRA_ENV=(RS_HOOKSECS=180)
run_factory "$I" true --until tests; S=$SUMMARY; L=$LOG
check "TC-004 two rows: tests 1 ❌ gate failed 3m, tests 2 ✅ 5m" rows_are "$S" \
  'tests · 1 · 1 · ❌ gate failed · 3m' 'tests · 2 · 1 · ✅ · 5m'
check "TC-004 the hook ran once, before the first attempt only" same "$(hook_runs "$L")" 1
check "TC-004 the comment sums both attempts: ✅ tests (8m)" line_is "$(progress "$I")" tests '✅ tests (8m)'

echo "no hook_before_tests, tests takes 4 min"
I=$(fresh_issue)
prepare "$I" tests
MODE=""; SECS="tests=240"; EXTRA_ENV=(RS_NOHOOK=1)
run_factory "$I" true --until tests
check "TC-005 the row is tests · 1 · 1 · ✅ · 4m, as before this change" rows_are "$SUMMARY" 'tests · 1 · 1 · ✅ · 4m'

echo "hook_before_tests prints, takes 3 min and fails"
I=$(fresh_issue)
prepare "$I" tests
MODE=""; SECS=""; EXTRA_ENV=(RS_HOOKSECS=180 RS_HOOKFAIL=1)
run_factory "$I" true; S=$SUMMARY; L=$LOG; B=$(progress "$I")
check "TC-006 the exit status is that of a run whose failing hook is instant" same "$RC" "$RC313"
check "TC-006 the run fails" test "$RC" != 0
check "TC-006 the stop comment is that of a run whose failing hook is instant" same "$(stop_body "$I" | normalized "$I")" "$STOP313"
check "TC-006 the hook's output is inside the group tests · attempt 1 · round 1" hook_in_group "$L"
check "TC-006 the row shows no duration: tests · 1 · 1 · ❌ error · —" rows_are "$S" 'tests · 1 · 1 · ❌ error · —'
check "TC-006 the comment's tests line shows no duration" no_duration_for "$B" tests
EXTRA_ENV=()

echo "run 1 passes spec to techspec, run 2 resumes at tests with the slow hook"
MODE=""; SECS="spec=60 usecases=120 testcases=180 techspec=300 tests=240"; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" true --until techspec
EXTRA_ENV=(RS_HOOKSECS=180)
run_factory "$I" true --until tests; S=$SUMMARY; B=$(progress "$I")
check "TC-008 run 2's summary is the one row tests · 1 · 1 · ✅ · 4m" rows_are "$S" 'tests · 1 · 1 · ✅ · 4m'
check "TC-008 the comment reads ✅ tests (4m)" line_is "$B" tests '✅ tests (4m)'
check "TC-008 the earlier stages keep their durations" same "$(stage_lines "$B" | head -4)" \
  "$(printf '%s\n' '✅ spec (1m)' '✅ usecases (2m)' '✅ testcases (3m)' '✅ techspec (5m)')"
EXTRA_ENV=()

# ---- documentation ----
echo "documentation and changelog"
cd "$ROOT"
for f in core/docs/WORKFLOW.md docs/OPERATING.md; do
  check "TC-025 $f names the heading Stages of #" grep -qF 'Stages of #' "$f"
  check "TC-025 $f speaks of the Duration column" grep -qw 'Duration' "$f"
  check "TC-025 $f speaks of the summary" grep -qiw 'summary' "$f"
done
# The entry of the release that brought the run summary (0.15.0), not whichever section is on top.
awk '/^## / {on = (index($0, "## 0.15.0") == 1 && (length($0) == 9 || substr($0, 10, 1) == " "))} on' CHANGELOG.md >"$WORK/changelog-0.15.0.md"
check "TC-025 the changelog's 0.15.0 section mentions the run summary" grep -qiE 'run summary|job summary|summary page' "$WORK/changelog-0.15.0.md"
check "TC-025 the changelog's 0.15.0 section mentions the stage durations" grep -qiE 'duration' "$WORK/changelog-0.15.0.md"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
