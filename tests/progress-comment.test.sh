#!/usr/bin/env bash
# The progress comment of an issue (#87): one comment, edited at every stage change, listing the stages of the change
# with their states and the links to the runs that ran them. Offline: stub `gh` (it keeps each issue's comments) and
# `claude`, a bare repository as the origin. The progress comment is read back as the owner sees it.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME
# These tests choose GitHub Actions or not per run; the runner of the tests may be GitHub Actions itself.
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=${PC_WORK:-$(mktemp -d)}; mkdir -p "$WORK"
[ -n "${PC_WORK:-}" ] || trap 'pkill -f "^sleep 6[0]$" 2>/dev/null || true; rm -rf "$WORK"' EXIT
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

# A progress comment: first line the factory marker, second line the progress marker (technical specification).
# shellcheck disable=SC2089,SC2090 # a jq expression, used as such
ISPROG='(.body | split("\n") | (.[0] == "<!-- agent-factory -->") and ((.[1] // "") | startswith("<!-- factory-progress ")))'
# shellcheck disable=SC2090
export ISPROG

# ---- stubs ----
BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; PCDIR=$WORK/pc; mkdir -p "$PCDIR"; export GHLOG PCDIR
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
# Stub gh. Each issue's comments are in $PCDIR/comments-<issue>.json ([{id, body}]). Every write is recorded in
# $PCDIR/events as "<seq> <create|edit|delete|comment|issue-body> <issue> <id>", its body in $PCDIR/body-<seq>.
# $PCDIR/refuse-create, refuse-edit and refuse-list make those calls fail (recorded in $PCDIR/refused).
echo "gh $*" >>"$GHLOG"
P=$PCDIR
store() { printf '%s/comments-%s.json' "$P" "$1"; }
next() { local f="$P/$1" n; n=$(cat "$f" 2>/dev/null || echo "$2"); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
record() { local s; s=$(next seq 0); echo "$s $1 $2 $3" >>"$P/events"; printf '%s' "$4" >"$P/body-$s"; }
add() {
  local f id; f=$(store "$1"); [ -s "$f" ] || echo '[]' >"$f"; id=$(next comment-id 5000)
  jq --argjson id "$id" --arg b "$2" '. + [{id: $id, body: $b}]' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; echo "$id"
}
refuse() { echo "$1 $2" >>"$P/refused"; echo "$3" >&2; exit 1; }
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
    if [ "$method" = GET ]; then
      [ ! -e "$P/refuse-list" ] || refuse list "$n" "error connecting to api.github.com (refused by the test)"
      out=$(cat "$(store "$n")" 2>/dev/null || echo '[]')
    else
      [ ! -e "$P/refuse-create" ] || refuse create "$n" "HTTP 403: Resource not accessible by integration (refused by the test)"
      id=$(add "$n" "$body"); record create "$n" "$id" "$body"
      out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}')
    fi
  elif [[ $path =~ issues/comments/([0-9]+)$ ]]; then
    id=${BASH_REMATCH[1]}
    if ! n=$(issue_of_comment "$id"); then echo '{"message":"Not Found"}'; echo "HTTP 404: Not Found" >&2; exit 1; fi
    f=$(store "$n")
    case $method in
      PATCH|POST|PUT)
        [ ! -e "$P/refuse-edit" ] || refuse edit "$n" "HTTP 403: Resource not accessible by integration (refused by the test)"
        jq --argjson id "$id" --arg b "$body" 'map(if .id == $id then .body = $b else . end)' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
        record edit "$n" "$id" "$body"
        out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}') ;;
      DELETE)
        jq --argjson id "$id" 'map(select(.id != $id))' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; record delete "$n" "$id" ""; out='' ;;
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
    printf '%s\n' "$body" >>"$GHLOG"
    id=$(add "$n" "$body"); record comment "$n" "$id" "$body" ;;
  "issue create")
    n=$(next issue-number 200); echo "$n" >>"$P/created"
    while [ $# -gt 0 ]; do [ "$1" != --body ] || printf '%s' "$2" >"$P/issue-body-$n"; shift; done
    echo "https://github.com/owner/repo/issues/$n" ;;
  "issue edit")
    n=$3
    while [ $# -gt 0 ]; do
      case $1 in --body) printf '%s' "$2" >"$P/issue-body-$n"; record issue-body "$n" - "$2" ;; --body-file) body=$(cat); printf '%s' "$body" >"$P/issue-body-$n"; record issue-body "$n" - "$body" ;; esac
      shift
    done ;;
  "pr list"|"issue list"|"issue close"|"label create") ;;
  "pr create") echo "https://github.com/owner/repo/pull/12" ;;
  "pr view") echo OPEN ;;
  "pr checks")
    if [ -e "$P/checks-fail" ] || { [ -e "$P/checks-once" ] && [ ! -e "$P/checks-done" ]; }; then
      touch "$P/checks-done"; echo '[{"name":"lint","bucket":"fail","link":"https://github.com/owner/repo/actions/runs/1/job/1"}]'
    else echo '[{"name":"lint","bucket":"pass","link":""}]'; fi ;;
  "pr merge") if [ -e "$P/merge-fail" ]; then echo "GraphQL: Pull Request is not mergeable" >&2; exit 1; fi ;;
  "pr comment") cat >/dev/null 2>&1 || true ;;
  "workflow run") echo "gh $*" >>"$P/workflow-runs" ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent: finds its stage in the prompt and writes what the stage produces. Before it works, it keeps the issue's
# progress comment as it is then: $PCDIR/snap/<issue>-<stage>-<k>, k counting that stage's agents on the issue.
# PC_MODE (words) shapes its runs:
#   specfail questions declined crash speclimit maxturns   the spec stage writes nothing, asks, declines, crashes,
#                                       hits the usage limit, or reaches its turn limit
#   blocked-env blocked-dependency blocked-issue blocked-base blocked-contract   the spec stage reports a block
#   nofp           the spec stage writes no-feature-path.md instead of a feature path
#   delete         the use-case writer's turn: the owner deletes the progress comment
#   tclimit        the first test designer hits the usage limit
#   techq          the technical specifier asks questions
#   single split   the technical specification names one component (server), or two (server and app) and a contract
#   testsfail      the test author writes no test
#   implonce implimit testproblem tpagain   the first developer fails the gate, hits the usage limit, or reports a
#                  test problem; tpagain: every developer reports one
#   conflict       every developer reports a requirement that contradicts a project rule (#112)
#   verifyonce verifyfail   the first verify fails, or every verify fails
#   triage2 triageblock     the first two triages block, or every triage blocks
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
out=$(sed -n 's/^- Write your \(findings\|decisions\|report\|summary\) to \(.*\)$/\2/p' <<<"$prompt" | head -1)
issue=$(grep -oE 'issue-[0-9]+' <<<"$change" | head -1); issue=${issue#issue-}
comments=$PCDIR/comments-$issue.json
has() { [[ " ${PC_MODE:-} " == *" $1 "* ]]; }
count() { local f="$PCDIR/count-$issue-$1" n; n=$(cat "$f" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
snap() { local k; mkdir -p "$PCDIR/snap"; k=$(count "snap-$1"); jq -r "[.[] | select($ISPROG)] | last | .body // \"\"" "$comments" >"$PCDIR/snap/$issue-$1-$k" 2>/dev/null || true; }
limit() { echo "You've hit your session limit · resets 11:10pm (UTC)"; exit 1; }
blocked() { printf '%s\n' "$1" >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; }
case "$prompt" in
  *"## Functional specifier"*)
    snap spec
    if has crash; then echo "the agent crashed"; exit 1; fi
    if has speclimit; then limit; fi
    if has maxturns; then echo '{"type":"result","subtype":"error_max_turns","is_error":true,"num_turns":150,"result":""}'; exit 0; fi
    if has blocked-env; then blocked $'Category: environment\nThe runner\'s disk is full.'; fi
    if has blocked-dependency; then blocked $'Category: dependency\nThe cart needs decimal.js 10, which is not in the repository.'; fi
    if has blocked-issue; then blocked $'Category: issue\nThe cart this request extends is built by #13, not on main yet.'; fi
    if has blocked-base; then blocked $'Category: base-branch\nTests outside this change fail.'; fi
    if has blocked-contract; then blocked $'Category: contract\nThe contract has no error for an empty cart.'; fi
    if ! has specfail; then
      mkdir -p docs/specifications/cart
      printf '# Cart\n\n| FR-CART-001 | The shopper adds an item; the cart shows it. |\n' >docs/specifications/cart/functional.md
      echo "**Cart**: the items a shopper chose." >docs/GLOSSARY.md
      case "$prompt" in
        *"verify stage is enabled"*)
          if has nofp; then echo "Nothing to drive: the change is internal." >"$change/no-feature-path.md"
          else printf '1. Add an item → the cart shows it\n' >"$change/feature-path.md"; fi ;;
      esac
      if has questions; then printf '1. Which currency does the cart show?\n' >"$change/questions.md"; fi
      if has declined; then echo "Payments are out of scope." >"$change/declined.md"; fi
    fi ;;
  *"## Use-case writer"*)
    snap usecases
    if has delete && [ -s "$comments" ]; then
      jq -r "[.[] | select($ISPROG) | .id] | .[]" "$comments" >>"$PCDIR/deleted-$issue"
      jq "map(select($ISPROG | not))" "$comments" >"$comments.tmp" && mv "$comments.tmp" "$comments"
    fi
    mkdir -p docs/use-cases/cart; echo "UC-CART-001 covers FR-CART-001" >docs/use-cases/cart/UC-CART-001-add.md ;;
  *"## Test designer"*)
    snap testcases
    if has tclimit && [ "$(count tclimit)" = 1 ]; then limit; fi
    printf '| TC-001 | FR-CART-001 | unit | Given an empty cart, When add, Then 1 item |\n' >"$change/testcases.md" ;;
  *"## Technical specifier"*)
    snap techspec
    mkdir -p docs/specifications/cart
    if has single; then echo "Change server/src/position.txt." >docs/specifications/cart/technical.md
    elif has split; then
      echo "Change server/src/position.txt and app/src/position.txt." >docs/specifications/cart/technical.md
      printf '# Contract\n\nGET /position → 200 {"lat": number}\n' >docs/specifications/cart/contract.md
    else echo "technical" >docs/specifications/cart/technical.md; fi
    if has techq; then printf '1. Which service owns the cart?\n' >"$change/questions.md"; fi ;;
  *"## Test author"*)
    snap tests
    if ! has testsfail; then printf '# TC-001 the cart shows the added item\ngrep -q implemented src/cart.txt\n' >src/cart.test.sh; fi ;;
  *"## Developer"*)
    snap implement
    n=$(count implement)
    if has implimit && [ "$n" = 1 ]; then limit; fi
    if has conflict; then blocked $'Category: conflict\nTS-CART-006 needs pino\nAGENTS.md: No dependencies'; fi
    if has tpagain || { has testproblem && [ "$n" = 1 ]; }; then
      echo "TC-001 checks the wrong file." >"$change/test-problem.md"; echo '{"result":"test problem"}'; exit 0
    fi
    if has implonce && [ "$n" = 1 ]; then echo broken >src/cart.txt; else echo implemented >src/cart.txt; fi ;;
  *"## Live-system verifier"*)
    snap verify
    n=$(count verify)
    if has verifyfail || { has verifyonce && [ "$n" = 1 ]; }; then
      echo '{"steps":[{"step":"Add an item","status":"fail","observed":"the cart stays empty"}],"findings":[]}' >"$out"
    else echo '{"steps":[{"step":"Add an item","status":"pass","observed":"1 item"}],"findings":[]}' >"$out"; fi ;;
  *"spec axis"*) echo '[]' >"$out" ;;
  *"standards axis"*) echo '[{"file":"src/cart.txt","line":1,"category":"nit","body":"name it better"}]' >"$out" ;;
  *"## Review triage"*)
    snap triage
    review=$(sed -n 's/^- Review to triage: //p' <<<"$prompt" | head -1)
    n=$(count triage)
    if has triageblock || { has triage2 && [ "$n" -le 2 ]; }; then
      jq '[.[] | {id, blocking: true, fix: "code", reason: "the name hides what it holds"}]' "$review" >"$out"
    else
      jq '[.[] | {id, blocking: false, reason: "style", followup: "note", title: "", todo: "rename it"}]' "$review" >"$out"
    fi ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

# ---- repository ----
git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/src" "$R/server/src" "$R/app/src"; cd "$R"
G init -q -b main; echo base >src/base.txt; echo s >server/src/base.txt; echo a >app/src/base.txt
G add -A; G commit -q -m init
G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
# One configuration, shaped per run by the environment: PC_COMPONENTS (a server without a system and an app with
# one), PC_START (a flat project with a system to verify), PC_BASEFAIL (the suite fails), PC_SCANFAIL.
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
if [ -n "${PC_COMPONENTS:-}" ]; then
  FACTORY_COMPONENTS=("server=server/" "app=app/")
  suite() { local t; for t in "$1"/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done; }
  component_server() { FACTORY_TEST_FILE_PATTERN='^server/.*\.test\.sh$'; project_tests() { suite server; }; }
  component_app() { FACTORY_TEST_FILE_PATTERN='^app/.*\.test\.sh$'; project_tests() { suite app; }; project_start() { sleep 60; }; }
else
  FACTORY_CODE_PATHS=("src/**")
  FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
  project_tests() {
    if [ -n "${PC_BASEFAIL:-}" ]; then echo "BASE-SUITE-FAILS"; return 1; fi
    local t; for t in src/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done
  }
  if [ -n "${PC_START:-}" ]; then project_start() { sleep 60; }; fi
fi
if [ -n "${PC_SCANFAIL:-}" ]; then project_security_scan() { echo "SCAN-FINDING: a token in src/cart.txt"; return 1; }; fi
EOF
mkdir -p .factory/local
cat >.factory/local/gates.sh <<'EOF'
# PC_GATE_LINES=<n>: the red gate prints GATE-LINE-01 … GATE-LINE-<n> and fails, on every attempt.
local_gate_red() {
  [ -n "${PC_GATE_LINES:-}" ] || return 0
  local i; for i in $(seq 1 "$PC_GATE_LINES"); do printf 'GATE-LINE-%02d\n' "$i"; done
  return 1
}
EOF
G add -A; G commit -q -m factory; G push -q origin main

# ---- helpers: runs ----
# run_factory <issue> <true|-> [factory arguments]: true runs as GitHub Actions run $RUN_ID of acme/app, - locally.
# MODE goes to the stub agent, EXTRA_ENV to the run. The log is in LOG, the exit status in RC.
# The clock (FACTORY_CLOCK, #88) never moves here: every finished stage line reads a duration of (0s).
MODE="" EXTRA_ENV=() RC=0 LOG="" RUN_ID=1001
echo 1800000000 >"$WORK/clock"
run_factory() {
  local n=$1 gha=$2; shift 2
  local -a env=(PC_MODE="$MODE" FACTORY_LOG_DIR="$WORK/logs/$n" FACTORY_SECURITY=0 FACTORY_CLOCK="$WORK/clock")
  [ "$gha" = - ] || env+=(GITHUB_ACTIONS="$gha" GITHUB_RUN_ID="$RUN_ID" GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=acme/app)
  env+=(${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"})
  LOG=$WORK/run-$n.log; [ ! -e "$LOG" ] || LOG=$WORK/run-$n-$RANDOM.log
  RC=0
  env -u GITHUB_ACTIONS -u GITHUB_RUN_ID "${env[@]}" .factory/core/bin/factory run "$n" "$@" >"$LOG" 2>&1 </dev/null || RC=$?
  # A run that stops mid-stage leaves its work uncommitted: the next one starts clean.
  git reset -q --hard; git clean -fdq
}
# prepare <issue> <state.json> [<path>=<content>...]: the work branch of a change left at some stage. @C/ is the change folder.
prepare() {
  local n=$1 st=$2 kv p; shift 2
  local C="docs/changes/2026-12-01-1200-issue-$n-add-items-to-the-cart"
  G switch -q -c "ai-dev/issue-$n" main
  mkdir -p "$C" src
  printf '%s\n' "$st" >"$C/state.json"
  printf '| TC-001 | FR-CART-001 | x |\n' >"$C/testcases.md"; echo implemented >src/cart.txt
  for kv in "$@"; do p=${kv%%=*}; p=${p/#@C\//$C/}; mkdir -p "$(dirname "$p")"; printf '%s\n' "${kv#*=}" >"$p"; done
  G add -A; G commit -q -m "state of #$n"; G push -q origin "ai-dev/issue-$n"; G switch -q main; G branch -q -D "ai-dev/issue-$n"
}
# set_state <issue> <jq filter>: the owner edits state.json on the work branch.
set_state() {
  local n=$1 f
  git fetch -q origin; G switch -q -C "ai-dev/issue-$n" "origin/ai-dev/issue-$n"
  f=$(git ls-files "docs/changes/*issue-$n-*/state.json" | head -1)
  jq "$2" "$f" >"$f.tmp"; mv "$f.tmp" "$f"
  G commit -q -am "the owner edits the state of #$n"; G push -q origin "ai-dev/issue-$n"; G switch -q main; G branch -q -D "ai-dev/issue-$n"
}
# state_stage <issue>: the stage recorded on the work branch
state_stage() {
  local b="origin/ai-dev/issue-$1"
  git fetch -q origin
  git show "$b:$(git ls-tree -r --name-only "$b" | grep -m1 "issue-$1-.*/state.json")" | jq -r .stage
}

# ---- helpers: the issue's comments ----
comments() { cat "$PCDIR/comments-$1.json" 2>/dev/null || echo '[]'; }
progress() { comments "$1" | jq -r "[.[] | select($ISPROG)] | last | .body // \"\""; }  # the progress comment now
progress_id() { comments "$1" | jq -r "[.[] | select($ISPROG)] | last | .id // \"\""; }
progress_count() { comments "$1" | jq "[.[] | select($ISPROG)] | length"; }
factory_count() { comments "$1" | jq '[.[] | select(.body | startswith("<!-- agent-factory -->"))] | length'; }
stop_count() { comments "$1" | jq '[.[] | select(.body | split("\n") | .[1] // "" | startswith("<!-- factory-stop "))] | length'; }
stop_body() { comments "$1" | jq -r '[.[] | select(.body | split("\n") | .[1] // "" | startswith("<!-- factory-stop "))] | last | .body // ""'; }
snap() { cat "$PCDIR/snap/$1-$2-$3" 2>/dev/null || true; }  # snap <issue> <stage> <k>: the comment while that agent ran
# events <issue> [type]: the recorded writes ("<seq> <type> <issue> <id>")
events() { awk -v n="$1" -v t="${2:-}" '$3 == n && (t == "" || $2 == t)' "$PCDIR/events" 2>/dev/null || true; }
event_count() { events "$1" "${2:-}" | grep -c . || true; }

# ---- helpers: reading a body ----
# rendered: the body as the owner reads it, without trailing whitespace and the HTML comment lines
rendered() { sed 's/[[:space:]]*$//' | grep -v '^<!--' || true; }
unlink() { sed -E 's/\[([a-z]+)\]\([^)]*\)/\1/g'; }
is_stage_line() { grep -E '^(⬜|🔄|✅|❌|⏸|~~)' || true; }
stage_of() { sed -E 's/^(⬜|🔄|✅|❌|⏸) +//; s/^\*\*//; s/^~~([a-z]+)~~.*/\1/; s/^\[([a-z]+)\].*/\1/; s/^([a-z]+).*/\1/'; }
headings() { printf '%s\n' "$1" | rendered | grep -E '^#+ Round ' | sed -E 's/^#+ //' || true; }
heading_count() { headings "$1" | grep -c . || true; }
# section <body> <k|last>: the lines of the k-th section (all lines when the body has no section heading)
section() {
  local k=$2
  [ "$k" != last ] || k=$(heading_count "$1")
  printf '%s\n' "$1" | rendered | awk -v k="$k" '/^#+ Round / {n++; next} k == 0 || n == k'
}
stage_lines() { section "$1" "${2:-last}" | is_stage_line; }
all_stage_lines() { printf '%s\n' "$1" | rendered | is_stage_line; }
stage_names() { stage_lines "$1" "${2:-last}" | stage_of; }
# line_of <body> <stage> [k]: the stage's line in the last (or k-th) section
line_of() {
  local l
  while IFS= read -r l; do
    if [ "$(stage_of <<<"$l")" = "$2" ]; then printf '%s\n' "$l"; return 0; fi
  done < <(stage_lines "$1" "${3:-last}")
  return 1
}
line_is() { [ "$(line_of "$1" "$2" "${4:-last}")" = "$3" ]; }                  # line_is <body> <stage> <line> [k]
uline_is() { [ "$(line_of "$1" "$2" "${4:-last}" | unlink)" = "$3" ]; }       # the same, links removed
line_matches() { line_of "$1" "$2" "${4:-last}" | grep -qE -- "$3"; }         # line_matches <body> <stage> <regex> [k]
running_count() { all_stage_lines "$1" | grep -c '^🔄' || true; }
# no_line_matches <body> <regex>: the body has stage lines, and none matches
no_line_matches() { local l; l=$(all_stage_lines "$1"); [ -n "$l" ] && ! grep -qE -- "$2" <<<"$l"; }
names_are() { local b=$1 k=$2; shift 2; [ "$(stage_names "$b" "$k")" = "$(printf '%s\n' "$@")" ]; }
lines_are() { local b=$1 k=$2; shift 2; [ "$(stage_lines "$b" "$k")" = "$(printf '%s\n' "$@")" ]; }
# others_pending <body> <stage>: every line of the last section but that stage's reads ⬜ <name>
others_pending() {
  local l n=0; while IFS= read -r l; do
    n=$((n + 1))
    [ "$(stage_of <<<"$l")" = "$2" ] || [ "$l" = "⬜ $(stage_of <<<"$l")" ] || return 1
  done < <(stage_lines "$1"); [ "$n" -gt 1 ]
}
# details <body>: the lines inside the <details> block(s)
details() { printf '%s\n' "$1" | sed 's/[[:space:]]*$//' | awk '/^<details/ {on = 1; next} /^<\/details>/ {on = 0} on'; }
has_details() { printf '%s\n' "$1" | grep -q '<details'; }
# details_follow <body> <stage>: the first non-blank line after the stage's line opens a <details> block
details_follow() {
  local l; l=$(line_of "$1" "$2") || return 1
  printf '%s\n' "$1" | sed 's/[[:space:]]*$//' | awk -v l="$l" 'found && NF {print; exit} $0 == l {found = 1}' | grep -q '^<details'
}
links_in() { grep -oE '\]\([^)]*\)' <<<"$1" | grep -c . || true; }
# linked_to <body> <stage> <run id> [k]: the stage's name links to that run of acme/app
linked_to() { line_matches "$1" "$2" "\[$2\]\(https://github\.com/acme/app/actions/runs/$3([^0-9)][^)]*)?\)" "${4:-last}"; }
# every_line_done <body>: the body has stage lines, each reads ✅ (linked or not) or is struck through with a reason
every_line_done() { local l; l=$(all_stage_lines "$1"); [ -n "$l" ] && ! grep -qvE '^(✅ |~~[a-z]+~~ .+)' <<<"$l"; }
same() { [ "$1" = "$2" ]; }
nonempty_same() { [ -n "$1" ] && [ "$1" = "$2" ]; }
# all_linked <body> <run id> <k|last> <stage>...: each of these stages links to that run
all_linked() { local b=$1 run=$2 k=$3 s; shift 3; for s in "$@"; do linked_to "$b" "$s" "$run" "$k" || return 1; done; }
# all_read <body> <format> <stage>...: each stage's line is the format with %s replaced by the stage
all_read() {
  local b=$1 f=$2 s want; shift 2
  for s in "$@"; do want=${f//%s/$s}; line_is "$b" "$s" "$want" || return 1; done
}
# no_link_on_pending <body>: it has ⬜ lines, and no ⬜ or ~~ line holds a link
no_link_on_pending() {
  local l; l=$(all_stage_lines "$1" | grep -E '^(⬜|~~)' || true)
  [ -n "$l" ] && ! grep -q http <<<"$l"
}
# settled_before_running <body>: every stage line before the 🔄 one reads ✅ or is struck through
settled_before_running() {
  local l; while IFS= read -r l; do
    case $l in "🔄 "*) return 0 ;; "✅ "*|"~~"*) ;; *) return 1 ;; esac
  done < <(all_stage_lines "$1"); return 1
}
# last_progress_body <issue>: the body of the last create or edit of the progress comment
last_progress_body() {
  local s; s=$(events "$1" | awk '$2 == "create" || $2 == "edit" {s = $1} END {print s}')
  [ -n "$s" ] && cat "$PCDIR/body-$s"
}
# progress_bodies_at_most_one_running <issue>: every recorded body (there is one at least) has at most one 🔄 line
progress_bodies_at_most_one_running() {
  local s n=0
  for s in $(events "$1" | awk '$2 == "create" || $2 == "edit" {print $1}'); do
    n=$((n + 1)); [ "$(running_count "$(cat "$PCDIR/body-$s")")" -le 1 ] || return 1
  done; [ "$n" -gt 0 ]
}
last_body_settled() { local b; b=$(last_progress_body "$1") && [ -n "$b" ] && [ "$(running_count "$b")" = 0 ]; }
# stop_after_progress <issue> <last progress write seq> <stop comment seq>
stop_after_progress() { [ "$2" -gt 0 ] && [ "$3" -gt "$2" ]; }
# same_lines_in_stop <stop body>: the stop comment quotes GATE-LINE-11 … 40 and not GATE-LINE-10
same_lines_in_stop() { grep -qx 'GATE-LINE-11' <<<"$1" && grep -qx 'GATE-LINE-40' <<<"$1" && ! grep -q 'GATE-LINE-10' <<<"$1"; }
# edits_only <issue> <comment id> [after seq]: every edit of the issue (after that write) is of that comment
edits_only() { [ -n "$2" ] && ! events "$1" edit | awk -v id="$2" -v s="${3:-0}" '$1 > s && $4 != id' | grep -q .; }
each_own_comment() { [ "$(progress_count "$1")" = 1 ] && [ "$(progress_count "$2")" = 1 ]; }
# up_to_date <body>: spec and usecases read passed (spec ran while the comment could not be written: its duration, if
# any, is not this case's subject)
up_to_date() { line_matches "$1" spec '^✅ spec( \([^)]*\))?$' && line_is "$1" usecases '✅ usecases (0s)'; }

# ---- unit: the renderer and the skip rules ----
UNIT=$WORK/unit; mkdir -p "$UNIT"
# render: progress_render on the JSON of stdin, trailing whitespace removed
render() { ( set +eu; source "$ROOT/core/bin/lib.sh"; source "$ROOT/core/bin/progress.sh"; progress_render ) 2>/dev/null | sed 's/[[:space:]]*$//' || true; }
# one <name> <state> [attempt round reason url detail]: a progress JSON with one section holding that stage alone
one() {
  jq -cn --arg n "$1" --arg s "$2" --argjson a "${3:-1}" --argjson r "${4:-1}" --arg why "${5:-}" --arg u "${6:-}" --arg d "${7:-}" \
    '{v: 1, sections: [{heading: "Round 1", from: $n, stages: [{name: $n, state: $s, attempt: $a, round: $r,
      run: (if $u == "" then "" else "1001" end), url: $u, reason: $why, detail: $d}]}]}'
}
# skip_of <stage> [setup]: skip_reason's verdict in a flat project with no system (setup changes it): the reason, or -
skip_of() {
  ( set +eu
    cd "$UNIT" || exit 1
    source "$ROOT/core/bin/lib.sh"
    FACTORY_SKIP_STAGES="" SMALL_CHANGE=0 COMPONENT="" FACTORY_COMPONENTS=()
    STATE=$UNIT/state.json CHANGE_DIR=$UNIT/change
    rm -rf "$CHANGE_DIR"; mkdir -p "$CHANGE_DIR"; echo '{"issue": 5, "stage": "spec", "round": 0}' >"$STATE"
    eval "${2:-}"
    if r=$(skip_reason "$1"); then printf '%s\n' "$r"; else echo -; fi ) 2>/dev/null
}
skip_is() { [ "$(skip_of "$1" "${3:-}")" = "$2" ]; }  # skip_is <stage> <reason|-> [setup]
COMPS='FACTORY_COMPONENTS=("server=server/" "app=app/")
component_server() { project_tests() { :; }; }
component_app() { project_tests() { :; }; project_start() { :; }; }'
state() { printf 'jq %q "$STATE" >"$STATE.tmp"; mv "$STATE.tmp" "$STATE"\n' "$1"; }  # state <jq filter>: setup code
URL=https://github.com/acme/app/actions/runs/1001

echo "the renderer: one line per state"
B=$(one tests pending | render)
check "TC-004 pending: ⬜ tests" lines_are "$B" last '⬜ tests'
B=$(one implement running 2 1 | render)
check "TC-004 running: 🔄 **implement** attempt 2 · round 1" lines_are "$B" last '🔄 **implement** attempt 2 · round 1'
B=$(one spec passed | render)
check "TC-004 passed: ✅ spec" lines_are "$B" last '✅ spec'
B=$(one tests failed 1 1 'gate failed' | render)
check "TC-004 failed: ❌ tests gate failed" lines_are "$B" last '❌ tests gate failed'
B=$(one spec stopped | render)
check "TC-004 stopped: ⏸ spec" lines_are "$B" last '⏸ spec'
B=$(one usecases skipped 1 1 'small change' | render)
check "TC-004 skipped: ~~usecases~~ small change" lines_are "$B" last '~~usecases~~ small change'
B=$(jq -cn '{v: 1, sections: [{heading: "Round 1", from: "tests", stages: [
  {name: "tests", state: "running", attempt: 1, round: 1, run: "", url: "", reason: "", detail: ""},
  {name: "implement", state: "running", attempt: 2, round: 1, run: "", url: "", reason: "", detail: ""}]}]}' | render)
check "TC-004 a state with two running stages renders one 🔄 line" same "$(running_count "$B")" 1
check "TC-004 and it is the later stage's" lines_are "$B" last '⏸ tests' '🔄 **implement** attempt 2 · round 1'
B=$(one spec passed 1 1 '' "$URL" | render)
check "TC-015 a stage that ran links its name to its run" lines_are "$B" last "✅ [spec]($URL)"
B=$(one implement running 1 2 '' "$URL" | render)
check "TC-015 a running stage too, its name in bold" lines_are "$B" last "🔄 **[implement]($URL)** attempt 1 · round 2"
B=$(one verify skipped 1 1 'small change' "$URL" | render)
check "TC-015 a skipped stage is never linked" lines_are "$B" last '~~verify~~ small change'
B=$(one tests failed 1 1 'gate failed' '' "$(printf 'GATE-LINE-%02d\n' 1 2 3)" | render)
check "TC-012 a failed stage with output: a <details> block right under its line" details_follow "$B" tests
check "TC-012 closed (no open attribute)" nope grep -qE '<details[^>]*open' <<<"$B"
check "TC-012 holding the output's lines" same "$(details "$B" | grep '^GATE-LINE-' | tr '\n' ' ')" 'GATE-LINE-01 GATE-LINE-02 GATE-LINE-03 '
B=$(one implement failed 1 1 'usage limit' | render)
check "TC-012 a failed stage without output has no <details> block" nope has_details "$B"

echo "the renderer: stage durations (#88)"
# timed <name> <state> <secs|null> [reason]: a stage of a progress JSON whose finished attempts took <secs> in all
timed() {
  jq -cn --arg n "$1" --arg s "$2" --argjson t "$3" --arg why "${4:-}" \
    '{name: $n, state: $s, attempt: 1, round: 1, run: "", url: "", reason: $why, detail: "", secs: $t}'
}
B=$(jq -cn --argjson a "$(timed tests passed 240)" --argjson b "$(timed implement failed 720 'gate failed')" \
  --argjson c "$(timed spec passed 480)" --argjson d "$(timed pr passed 45)" --argjson e "$(timed merge stopped 3900)" \
  '{v: 1, sections: [{heading: "Round 1", from: "spec", stages: [$c, $a, $b, $d, $e]}]}' | render)
check "TC-021 240 s: ✅ tests (4m)" line_is "$B" tests '✅ tests (4m)'
check "TC-021 720 s, failed: ❌ implement (12m) gate failed" line_is "$B" implement '❌ implement (12m) gate failed'
check "TC-021 180 s + 300 s: ✅ spec (8m)" line_is "$B" spec '✅ spec (8m)'
check "TC-021 45 s: ✅ pr (45s)" line_is "$B" pr '✅ pr (45s)'
check "TC-021 3900 s, stopped: ⏸ merge (1h 05m)" line_is "$B" merge '⏸ merge (1h 05m)'
B=$(jq -cn --argjson a "$(timed spec passed 240)" --argjson b "$(timed usecases passed null)" --argjson c "$(timed testcases failed 60 'gate failed')" \
  '{v: 1, sections: [{heading: "Round 1", from: "spec", stages: [$a, $b, $c]}]}' | render)
check "TC-022 a stage with an attempt of unknown duration shows none: ✅ usecases" line_is "$B" usecases '✅ usecases'
check "TC-022 the other stages keep theirs: ✅ spec (4m)" line_is "$B" spec '✅ spec (4m)'
check "TC-022 the other stages keep theirs: ❌ testcases (1m) gate failed" line_is "$B" testcases '❌ testcases (1m) gate failed'

echo "the renderer: sections"
B=$(jq -cn --arg u "$URL" '
  def st(n; s; u; r): {name: n, state: s, attempt: 1, round: 1, run: (if u == "" then "" else "1001" end), url: u, reason: r, detail: ""};
  {v: 1, sections: [
    {heading: "Round 1", from: "spec", stages: ((["spec", "usecases", "testcases", "techspec", "tests", "implement"] | map(st(.; "passed"; $u; "")))
      + (["verify", "pr", "review", "triage", "merge"] | map(st(.; "skipped"; ""; "not reached"))))},
    {heading: "Round 1 · back to tests after a test problem", from: "tests",
      stages: (["tests", "implement", "verify", "pr", "review", "triage", "merge"] | map(st(.; "pending"; ""; "")))}]}' | render)
check "TC-021 one heading per section, in order" same "$(headings "$B")" "$(printf '%s\n' 'Round 1' 'Round 1 · back to tests after a test problem')"
check "TC-021 the first section keeps its ✅ stages and their links, and the stages not run read not reached" lines_are "$B" 1 \
  "✅ [spec]($URL)" "✅ [usecases]($URL)" "✅ [testcases]($URL)" "✅ [techspec]($URL)" "✅ [tests]($URL)" "✅ [implement]($URL)" \
  '~~verify~~ not reached' '~~pr~~ not reached' '~~review~~ not reached' '~~triage~~ not reached' '~~merge~~ not reached'
check "TC-021 the new section lists tests … merge" lines_are "$B" 2 \
  '⬜ tests' '⬜ implement' '⬜ verify' '⬜ pr' '⬜ review' '⬜ triage' '⬜ merge'

echo "the skip rules (skip_reason)"
check "TC-005 factory:small: usecases, small change" skip_is usecases 'small change' 'SMALL_CHANGE=1'
check "TC-005 factory:small without components: techspec, small change" skip_is techspec 'small change' 'SMALL_CHANGE=1'
check "TC-005 factory:small with components: techspec is not skipped" skip_is techspec - "SMALL_CHANGE=1; $COMPS"
check "TC-005 factory:small with components: usecases, small change" skip_is usecases 'small change' "SMALL_CHANGE=1; $COMPS"
check "TC-005 factory:small skips nothing else (testcases)" skip_is testcases - 'SMALL_CHANGE=1'
check "TC-005 FACTORY_SKIP_STAGES=verify: skipped by configuration" skip_is verify 'skipped by configuration' 'FACTORY_SKIP_STAGES=verify; project_start() { :; }'
check "TC-005 FACTORY_SKIP_STAGES=usecases: skipped by configuration" skip_is usecases 'skipped by configuration' 'FACTORY_SKIP_STAGES=usecases'
check "TC-005 two reasons (factory:small and FACTORY_SKIP_STAGES=usecases): the first of the table, small change" \
  skip_is usecases 'small change' 'SMALL_CHANGE=1; FACTORY_SKIP_STAGES=usecases'
check "TC-005 the change's component has no project_start: no system to verify" skip_is verify 'no system to verify' \
  "$COMPS; $(state '.components = ["server"] | .stage = "tests"'); activate_component server"
check "TC-033 no components and no project_start: verify, no system to verify" skip_is verify 'no system to verify'
check "TC-033 with components, one with a project_start: verify stays pending" skip_is verify - "$COMPS"
check "TC-033 a flat project with a project_start: verify stays pending" skip_is verify - 'project_start() { :; }'
check "TC-005 no-feature-path.md written after spec passed: no feature path" skip_is verify 'no feature path' \
  "project_start() { :; }; $(state '.stage = "usecases"'); echo internal >\"\$CHANGE_DIR/no-feature-path.md\""
check "TC-005 before spec passed, no feature path is not known: pending" skip_is verify - 'project_start() { :; }'
check "TC-005 a technical specification binding one component: no split" skip_is split 'no split' "$COMPS; $(state '.components = ["server"] | .stage = "tests"')"
check "TC-005 split before the components are known: pending" skip_is split - "$COMPS"
check "TC-005 a change across two components is split: split is not skipped" skip_is split - "$COMPS; $(state '.components = ["server", "app"] | .stage = "split"')"
SUB="$COMPS; $(state '.components = ["server"] | .split_parent = 12 | .stage = "testcases"'); activate_component server"
for s in spec usecases techspec; do
  check "TC-005 one component's part of split change #12: $s, in the split change #12" skip_is "$s" 'in the split change #12' "$SUB"
done
check "TC-005 one component's part of split change #12: split is skipped too" nope skip_is split - "$SUB"
check "TC-005 one component's part of split change #12: its own stages are not (testcases)" skip_is testcases - "$SUB"
SPLIT="$COMPS; $(state '.components = ["server", "app"] | .stage = "split"')"
for s in tests implement verify pr review triage merge; do
  check "TC-005 a split change: $s, built in the sub-issues" skip_is "$s" 'built in the sub-issues' "$SPLIT"
done

# ---- integration ----
echo "a run from spec to the merge, in GitHub Actions (run 1001)"
MODE=""; EXTRA_ENV=(); RUN_ID=1001
I=$(fresh_issue)
run_factory "$I" true; L=$LOG; B=$(progress "$I"); U=$(snap "$I" usecases 1)
check "TC-001 the run ends without error" same "$RC" 0
check "TC-001 the issue has exactly one progress comment" same "$(progress_count "$I")" 1
check "TC-001 it starts with the factory marker" same "$(head -1 <<<"$B")" '<!-- agent-factory -->'
check "TC-001 it was created once" same "$(event_count "$I" create)" 1
check "TC-001 and edited after that" test "$(event_count "$I" edit)" -ge 1
check "TC-001 the issue body is still exactly as it was" same "$(gh issue view "$I" --json body,author | jq -r .body)" 'As a shopper I want to add items.'
check "TC-001 the issue body was never written" same "$(event_count "$I" issue-body)" 0
check "TC-001 no gh issue edit --body" nope grep -qE "^gh issue edit $I .*--body" "$GHLOG"
check "TC-009 no recorded body of the comment has more than one 🔄 line" progress_bodies_at_most_one_running "$I"
check "TC-009 the last recorded body has none" last_body_settled "$I"
check "TC-015 while usecases runs, spec links to run 1001" linked_to "$U" spec 1001
check "TC-015 spec reads ✅ [spec](…/runs/1001…) (0s)" line_matches "$U" spec '^✅ \[spec\]\(https://github\.com/acme/app/actions/runs/1001[^)]*\) \(0s\)$'
check "TC-015 the running line is linked the same way" \
  line_matches "$U" usecases '^🔄 \*\*\[usecases\]\(https://github\.com/acme/app/actions/runs/1001[^)]*\)\*\* attempt 1 · round 1$'
check "TC-015 pending and skipped lines have no link" no_link_on_pending "$U"
check "TC-022 after the merge, every line reads ✅ or is struck through with a reason" every_line_done "$B"
check "TC-022 no 🔄, ❌, ⏸ or ⬜ line remains" no_line_matches "$B" '^(🔄|❌|⏸|⬜)'
check "TC-022 the stages that ran are ✅, linked to their run" all_linked "$B" 1001 last spec usecases testcases techspec tests implement pr review triage merge
check "TC-022 they read ✅" bash -c '[ "$(printf "%s\n" "$1" | grep -c "^✅ ")" = 10 ]' _ "$(all_stage_lines "$B")"
check "TC-033 a project without components and without project_start: ~~verify~~ no system to verify" line_is "$B" verify '~~verify~~ no system to verify'
check "TC-030 the progress comment carries the factory marker" grep -qF '<!-- agent-factory -->' <<<"$B"
check "TC-030 no stop marker in it" nope grep -qF '<!-- factory-stop' <<<"$B"
check "TC-030 no /factory command in it" nope grep -qE '(^|[[:space:]])/factory' <<<"$B"
check "TC-030 the supervisor classifies it as a factory comment, which starts nothing" same "$(PC_BODY=$B node --input-type=module -e "
  const { classify } = await import('$ROOT/core/bin/supervisor.mjs');
  console.log(classify({ author: 'owner', body: process.env.PC_BODY, createdAt: '2026-12-10T00:00:00Z' }, ['owner']).kind);" 2>/dev/null)" factory
check "TC-030 the workflow's comment trigger ignores bodies with the factory marker" \
  grep -qF "!contains(github.event.comment.body, '<!-- agent-factory -->')" "$ROOT/templates/github/workflows/factory.yml"
check "TC-030 no workflow run was launched" test ! -s "$PCDIR/workflow-runs"
check "TC-030 no factory run was launched by an update" nope grep -q '^gh workflow run' "$GHLOG"

echo "a resumed run, then the owner moves the stage back by hand"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
RUN_ID=1001; run_factory "$I" true --until testcases
RUN_ID=1002; run_factory "$I" true --until techspec; B=$(progress "$I")
check "TC-001 a resumed run adds no comment: one progress comment" same "$(progress_count "$I")" 1
check "TC-001 created once over both runs" same "$(event_count "$I" create)" 1
check "TC-018 techspec, run by the second run, links to it" linked_to "$B" techspec 1002
set_state "$I" '.stage = "usecases"'
RUN_ID=1003; run_factory "$I" true --until usecases; B=$(progress "$I")
check "TC-018 still one progress comment" same "$(progress_count "$I")" 1
check "TC-020 a manual move back starts a section headed Round 1 · back to usecases, with no cause" \
  same "$(headings "$B" | tail -1)" 'Round 1 · back to usecases'
check "TC-020 the first section is headed Round 1" same "$(headings "$B" | head -1)" 'Round 1'
check "TC-018 the stage run again links to the later run" linked_to "$B" usecases 1003
check "TC-018 the stages not run again keep their links: spec, run 1001" linked_to "$B" spec 1001 1
check "TC-018 the stages not run again keep their links: techspec, run 1002" linked_to "$B" techspec 1002 1
check "TC-018 the earlier usecases line keeps its run 1001 link" linked_to "$B" usecases 1001 1

echo "a project with components, without labels (local)"
MODE=single; EXTRA_ENV=(PC_COMPONENTS=1)
I=$(fresh_issue)
run_factory "$I" - --until spec; S=$(snap "$I" spec 1); B=$(progress "$I")
check "TC-002 the first section lists the 12 stages, in order" names_are "$S" last spec usecases testcases techspec split tests implement verify pr review triage merge
check "TC-002 spec reads 🔄 **spec** attempt 1 · round 1" line_is "$S" spec '🔄 **spec** attempt 1 · round 1'
check "TC-002 the 11 others read ⬜" others_pending "$S" spec
check "TC-006 while spec runs, verify is pending" line_is "$S" verify '⬜ verify'
check "TC-006 split is pending while the components are not known" line_is "$S" split '⬜ split'
check "TC-006 spec passed with a feature path: verify stays pending" line_is "$B" verify '⬜ verify'
check "TC-006 split still pending after spec" line_is "$B" split '⬜ split'
run_factory "$I" - --until techspec; B=$(progress "$I")
check "TC-023 a technical specification binding one component: ~~split~~ no split" line_is "$B" split '~~split~~ no split'
check "TC-005 the component (server) has no project_start: ~~verify~~ no system to verify" line_is "$B" verify '~~verify~~ no system to verify'
check "TC-001 one progress comment over both runs" same "$(progress_count "$I")" 1
MODE=nofp
I=$(fresh_issue)
run_factory "$I" - --until spec; S=$(snap "$I" spec 1); B=$(progress "$I")
check "TC-006 before spec passes, verify is pending (not decidable)" line_is "$S" verify '⬜ verify'
check "TC-006 after a spec run that wrote no-feature-path.md: ~~verify~~ no feature path" line_is "$B" verify '~~verify~~ no feature path'

echo "a small change in a project with a system to verify (local)"
I=$(fresh_issue)
echo factory:small >"$PCDIR/labels-$I"; MODE=""; EXTRA_ENV=(PC_START=1)
run_factory "$I" - --until spec; S=$(snap "$I" spec 1)
check "TC-003 the comment is exactly these lines" lines_are "$S" last '🔄 **spec** attempt 1 · round 1' '~~usecases~~ small change' '⬜ testcases' \
  '~~techspec~~ small change' '⬜ tests' '⬜ implement' '⬜ verify' '⬜ pr' '⬜ review' '⬜ triage' '⬜ merge'
check "TC-003 no line mentions split" nope grep -q split <<<"$(printf '%s\n' "$S" | rendered)"
check "TC-003 it is there at the start of the run" test -n "$S"

echo "verify skipped by configuration (local)"
MODE=""; EXTRA_ENV=(PC_START=1 FACTORY_SKIP_STAGES=verify)
I=$(fresh_issue)
run_factory "$I" - --until spec; S=$(snap "$I" spec 1)
check "TC-005 FACTORY_SKIP_STAGES=verify: ~~verify~~ skipped by configuration" line_is "$S" verify '~~verify~~ skipped by configuration'
check "TC-005 and no other line is struck through" same "$(all_stage_lines "$S" | grep -c '^~~' || true)" 1

echo "an issue labelled factory:small after its first run (local)"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" - --until usecases
echo factory:small >"$PCDIR/labels-$I"
run_factory "$I" - --until testcases; S=$(snap "$I" testcases 1)
check "TC-007 usecases, passed in the first run, stays ✅" line_is "$S" usecases '✅ usecases (0s)'
check "TC-007 techspec reads ~~techspec~~ small change" line_is "$S" techspec '~~techspec~~ small change'

echo "implement fails its first attempt (GitHub Actions)"
MODE=implonce; EXTRA_ENV=(); RUN_ID=1001
I=$(fresh_issue)
run_factory "$I" true --until implement; L=$LOG; S=$(snap "$I" implement 2); B=$(progress "$I")
check "TC-008 while the second attempt runs: 🔄 **implement** attempt 2 · round 1" uline_is "$S" implement '🔄 **implement** attempt 2 · round 1'
check "TC-008 the log's group of that attempt has the same numbers" grep -qx '::group::implement · attempt 2 · round 1' "$L"
check "TC-008 every stage before it is ✅ or struck through" settled_before_running "$S"
check "TC-008 exactly one 🔄 in the comment" same "$(running_count "$S")" 1
check "TC-016 implement has one link, not two" same "$(links_in "$(line_of "$B" implement)")" 1
check "TC-016 the link of its latest attempt's run" linked_to "$B" implement 1001

echo "spec asks questions (local)"
MODE=questions; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" -; B=$(progress "$I")
check "TC-010 the comment shows ⏸ spec, with no failure reason" line_is "$B" spec '⏸ spec (0s)'
check "TC-010 no 🔄 line" same "$(running_count "$B")" 0
check "TC-010 the stop comment is posted" grep -q '"reason":"questions"' <<<"$(stop_body "$I")"

echo "one run per stop cause (local)"
# stop_case <issue> <stage> <expected line> <stop reason>: checks the run that just stopped
stop_case() {
  local n=$1 stage=$2 want=$3 why=$4 b; b=$(progress "$n")
  check "TC-011 $why: the $stage line reads '$want'" line_is "$b" "$stage" "$want"
  check "TC-011 $why: no 🔄 remains" same "$(running_count "$b")" 0
  check "TC-011 $why: the stop comment is posted" grep -qF "\"reason\":\"$why\"" <<<"$(stop_body "$n")"
}
EXTRA_ENV=()
MODE=specfail; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) gate failed' gate
MODE=blocked-env; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) blocked' blocked-env
MODE=blocked-dependency; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) blocked' dependency
MODE=blocked-issue; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) blocked' waiting-issue
MODE=blocked-base; EXTRA_ENV=(PC_BASEFAIL=1); I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) blocked' base-bug; EXTRA_ENV=()
MODE=blocked-contract; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) blocked' contract
MODE=speclimit; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) usage limit' usage-limit
check "TC-012 a failed stage that is not a gate failure (usage limit) has no <details>" nope has_details "$(progress "$I")"
MODE=crash; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) error' error
MODE=maxturns; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '❌ spec (0s) error' agent-limit
MODE=declined; I=$(fresh_issue); run_factory "$I" -; stop_case "$I" spec '⏸ spec (0s)' declined
MODE=""
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"merge\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}"
EXTRA_ENV=(FACTORY_SECURITY=1 PC_SCANFAIL=1); run_factory "$I" -; stop_case "$I" merge '❌ merge (0s) gate failed' security; EXTRA_ENV=()
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"implement\", \"round\": 0, \"series_start\": 0, \"pr\": \"\", \"test_problem_returns\": 1}"
MODE=tpagain; run_factory "$I" -; stop_case "$I" implement '⏸ implement (0s)' test-problem
# #112: a conflict stop at implement is a stop for the owner, and no stage after it is shown as started.
# later_pending <body> <stage>: every line after the stage's line in the last section reads ⬜ <name> or is struck through.
later_pending() {
  local l after=0 n=0; while IFS= read -r l; do
    if [ $after = 1 ]; then n=$((n + 1)); [ "$l" = "⬜ $(stage_of <<<"$l")" ] || [[ $l == '~~'* ]] || return 1; fi
    [ "$(stage_of <<<"$l")" != "$2" ] || after=1
  done < <(stage_lines "$1"); [ "$n" -gt 0 ]
}
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"implement\", \"round\": 0, \"series_start\": 0, \"pr\": \"\"}"
MODE=conflict; run_factory "$I" -; MODE=""; B=$(progress "$I")
check "#112 TC-011 a conflict stop shows the implement line as '⏸ implement (0s)'" line_is "$B" implement '⏸ implement (0s)'
check "#112 TC-011 no later stage is shown as started" later_pending "$B" implement
check "#112 TC-011 the stop comment is the conflict stop" grep -qF '"reason":"conflict"' <<<"$(stop_body "$I")"
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"triage\", \"round\": 1, \"series_start\": 0, \"extra_series\": 1, \"pr\": \"12\"}" \
  '@C/review-r1.json=[{"id":"R1-01","file":"src/cart.txt","line":1,"category":"bug","body":"wrong total","axis":"standards"}]'
MODE=triageblock; EXTRA_ENV=(FACTORY_MAX_ROUNDS=1); run_factory "$I" -; stop_case "$I" triage '⏸ triage (0s)' max-rounds; EXTRA_ENV=()
MODE=""
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"merge\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}"
touch "$PCDIR/checks-fail"; EXTRA_ENV=(FACTORY_MAX_CHECKS=0); run_factory "$I" -; rm -f "$PCDIR/checks-fail"; EXTRA_ENV=()
stop_case "$I" merge '⏸ merge (0s)' checks
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"merge\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}" '.github/workflows/extra.yml=on: push'
run_factory "$I" -; stop_case "$I" merge '⏸ merge (0s)' sensitive
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"merge\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}" 'db/migrations/001.sql=ALTER TABLE cart ADD COLUMN qty int;'
run_factory "$I" -; stop_case "$I" merge '⏸ merge (0s)' one-way
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"merge\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}"
touch "$PCDIR/merge-fail"; run_factory "$I" -; rm -f "$PCDIR/merge-fail"; stop_case "$I" merge '⏸ merge (0s)' merge-failed
# verify fails again after its returns: the run stops for the owner, never as a failure.
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"verify\", \"round\": 0, \"series_start\": 0, \"pr\": \"\", \"verify_returns\": 2}" '@C/feature-path.md=1. Add an item → the cart shows it'
MODE=verifyfail; EXTRA_ENV=(PC_START=1); run_factory "$I" -; EXTRA_ENV=(); stop_case "$I" verify '⏸ verify (0s)' verify
check "TC-011 verify: stopped for the owner, no ❌ line" no_line_matches "$(progress "$I")" '^❌'
# A merge conflict the merge agent cannot resolve, when the tests stage merges the base branch.
G switch -q main; echo base >src/conflict.txt; G add -A; G commit -q -m "conflict base"; G push -q origin main
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"tests\", \"round\": 0, \"series_start\": 0, \"pr\": \"\"}" 'src/conflict.txt=branch side'
G switch -q main; echo "main side" >src/conflict.txt; G commit -q -am "main moves"; G push -q origin main
MODE=""; run_factory "$I" -; stop_case "$I" tests '⏸ tests (0s)' merge-conflict

echo "the tests gate fails on both attempts with 40 lines of output (local)"
MODE=""; EXTRA_ENV=(PC_GATE_LINES=40)
I=$(fresh_issue)
run_factory "$I" -; B=$(progress "$I")
check "TC-012 tests reads ❌ tests (0s) gate failed" line_is "$B" tests '❌ tests (0s) gate failed'
check "TC-012 a <details> block follows its line" details_follow "$B" tests
check "TC-012 closed: no open attribute" nope grep -qE '<details[^>]*open' <<<"$B"
check "TC-012 it holds exactly GATE-LINE-11 … GATE-LINE-40" same "$(details "$B" | grep '^GATE-LINE-')" "$(printf 'GATE-LINE-%02d\n' $(seq 11 40))"
check "TC-012 and not GATE-LINE-10" nope grep -q 'GATE-LINE-10' <<<"$B"
S=$(stop_body "$I")
check "TC-012 the stop comment is posted with the same last lines" same_lines_in_stop "$S"
check "TC-013 two factory comments: the progress comment and the stop comment" same "$(factory_count "$I")" 2
check "TC-013 one of them is the progress comment, without a stop marker" same "$(progress_count "$I")" 1
check "TC-013 the other is the stop comment" same "$(stop_count "$I")" 1
last_write=$(events "$I" | awk '$2 == "create" || $2 == "edit" {s = $1} END {print s + 0}')
stop_seq=$(events "$I" comment | awk 'NR == 1 {print $1 + 0}')
check "TC-013 the stop comment is posted after the progress comment's last edit" stop_after_progress "$I" "$last_write" "${stop_seq:-0}"
run_factory "$I" -
check "TC-013 a second stop in a later run adds a second stop comment" same "$(stop_count "$I")" 2
check "TC-013 and no second progress comment" same "$(progress_count "$I")" 1

echo "a gate output shorter than 30 lines, then a resume (local)"
MODE=""; EXTRA_ENV=(PC_GATE_LINES=5)
I=$(fresh_issue)
run_factory "$I" -; B=$(progress "$I")
check "TC-012 a short output is quoted whole" same "$(details "$B" | grep '^GATE-LINE-')" "$(printf 'GATE-LINE-%02d\n' 1 2 3 4 5)"
EXTRA_ENV=()
run_factory "$I" - --until tests; S=$(snap "$I" tests 3)
check "TC-014 the resumed tests line is running again" line_is "$S" tests '🔄 **tests** attempt 1 · round 1'
check "TC-014 a gate failure's <details> disappears on resume" nope has_details "$S"

echo "a usage limit in implement, then a relaunch (local)"
MODE=implimit; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" -; B=$(progress "$I")
check "TC-014 the first run stops with ❌ implement (0s) usage limit" line_is "$B" implement '❌ implement (0s) usage limit'
run_factory "$I" - --until implement; S=$(snap "$I" implement 2)
check "TC-014 the relaunch runs implement again: 🔄 **implement** attempt 1 · round 1" line_is "$S" implement '🔄 **implement** attempt 1 · round 1'
check "TC-014 in the same section" same "$(heading_count "$S")" 1
check "TC-014 with no failure reason left" nope grep -q 'usage limit' <<<"$(printf '%s\n' "$S" | rendered)"
check "TC-014 and no <details>" nope has_details "$S"
check "TC-014 still one progress comment" same "$(progress_count "$I")" 1

echo "run 1001 stops on a usage limit in testcases, run 1002 resumes"
MODE=tclimit; EXTRA_ENV=()
I=$(fresh_issue)
RUN_ID=1001; run_factory "$I" true
RUN_ID=1002; run_factory "$I" true --until tests; B=$(progress "$I")
check "TC-017 still one progress comment" same "$(progress_count "$I")" 1
check "TC-017 spec links to run 1001" linked_to "$B" spec 1001
check "TC-017 usecases links to run 1001" linked_to "$B" usecases 1001
check "TC-017 testcases links to run 1002" linked_to "$B" testcases 1002
check "TC-017 tests links to run 1002" linked_to "$B" tests 1002

echo "triage sends the change back to implement twice (GitHub Actions)"
MODE=triage2; EXTRA_ENV=(); RUN_ID=1001
I=$(fresh_issue)
run_factory "$I" true; S=$(snap "$I" implement 2); B=$(progress "$I")
check "TC-019 the run ends without error" same "$RC" 0
check "TC-019 when round 2 starts, two sections" same "$(heading_count "$S")" 2
check "TC-020 the first section is headed Round 1" same "$(headings "$S" | head -1)" 'Round 1'
check "TC-019 the second is headed Round 2 · back to implement after triage" same "$(headings "$S" | sed -n 2p)" 'Round 2 · back to implement after triage'
check "TC-019 the first section keeps its ✅ stages and links" all_linked "$S" 1001 1 spec usecases testcases techspec tests implement pr review triage
check "TC-019 they read ✅" bash -c '[ "$(printf "%s\n" "$1" | grep -c "^✅ ")" = 9 ]' _ "$(stage_lines "$S" 1)"
check "TC-019 its merge reads ~~merge~~ not reached" line_is "$S" merge '~~merge~~ not reached' 1
check "TC-019 the new section lists implement … merge" names_are "$S" 2 implement verify pr review triage merge
check "TC-019 its implement line: 🔄 **implement** attempt 1 · round 2" uline_is "$S" implement '🔄 **implement** attempt 1 · round 2' 2
check "TC-021 the skip rules apply in the new section" line_is "$S" verify '~~verify~~ no system to verify' 2
check "TC-020 a third round adds a third section" same "$(heading_count "$B")" 3
check "TC-020 headed Round 3 · back to implement after triage" same "$(headings "$B" | sed -n 3p)" 'Round 3 · back to implement after triage'
check "TC-020 the first section is unchanged" nonempty_same "$(stage_lines "$B" 1)" "$(stage_lines "$S" 1)"
check "TC-020 the second keeps its heading" same "$(headings "$B" | sed -n 2p)" 'Round 2 · back to implement after triage'
check "TC-022 after the merge, no 🔄, ❌, ⏸ or ⬜ line remains" no_line_matches "$B" '^(🔄|❌|⏸|⬜)'

echo "going back after a test problem, after verify, after the pull request's checks (local)"
MODE=testproblem; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" - --until implement; B=$(progress "$I")
check "TC-020 a test problem: Round 1 · back to tests after a test problem" same "$(headings "$B" | tail -1)" 'Round 1 · back to tests after a test problem'
check "TC-020 the new section starts at tests" same "$(stage_names "$B" | head -1)" tests
MODE=verifyonce; EXTRA_ENV=(PC_START=1)
I=$(fresh_issue)
run_factory "$I" - --until verify; B=$(progress "$I")
check "TC-020 a verify failure: Round 1 · back to implement after verify" same "$(headings "$B" | tail -1)" 'Round 1 · back to implement after verify'
check "TC-020 the new section starts at implement" same "$(stage_names "$B" | head -1)" implement
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"merge\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}"
touch "$PCDIR/checks-once"; rm -f "$PCDIR/checks-done"
run_factory "$I" - --until merge; B=$(progress "$I")
rm -f "$PCDIR/checks-once" "$PCDIR/checks-done"
check "TC-020 failed checks: Round 2 · back to implement after the pull request's checks" \
  same "$(headings "$B" | tail -1)" "Round 2 · back to implement after the pull request's checks"

echo "a small change merged (local)"
I=$(fresh_issue)
echo factory:small >"$PCDIR/labels-$I"; MODE=""; EXTRA_ENV=()
run_factory "$I" -; B=$(progress "$I")
check "TC-022 factory:small: the run ends without error" same "$RC" 0
check "TC-022 factory:small: every line reads ✅ or is struck through with a reason" every_line_done "$B"
check "TC-022 factory:small: no 🔄, ❌, ⏸ or ⬜ line remains" no_line_matches "$B" '^(🔄|❌|⏸|⬜)'
check "TC-022 factory:small: the stages that ran are ✅" all_read "$B" '✅ %s (0s)' spec testcases tests implement pr review triage merge

echo "a split change and one of its sub-issues (local)"
MODE="split"; EXTRA_ENV=(PC_COMPONENTS=1); : >"$PCDIR/created"
ISSUE_SPLIT=$(fresh_issue)
run_factory "$ISSUE_SPLIT" -; B=$(progress "$ISSUE_SPLIT")
check "TC-023 the parent run ends without error" same "$RC" 0
check "TC-023 split is ✅" line_is "$B" split '✅ split (0s)'
check "TC-023 the stages after split read built in the sub-issues" all_read "$B" '~~%s~~ built in the sub-issues' tests implement verify pr review triage merge
check "TC-023 no 🔄 line" same "$(running_count "$B")" 0
SUBN=$(head -1 "$PCDIR/created")
MODE=""
run_factory "$SUBN" - --until testcases; S=$(snap "$SUBN" testcases 1)
for s in spec usecases techspec; do
  check "TC-023 in the sub-issue: ~~$s~~ in the split change #$ISSUE_SPLIT" line_is "$S" "$s" "~~$s~~ in the split change #$ISSUE_SPLIT"
done
check "TC-023 in the sub-issue: split is struck through" line_matches "$S" split '^~~split~~ .+'
check "TC-023 in the sub-issue: testcases is running" line_matches "$S" testcases '^🔄 \*\*testcases\*\* '
check "TC-023 each issue has its own progress comment" each_own_comment "$SUBN" "$ISSUE_SPLIT"
EXTRA_ENV=()

echo "a local run that stops on questions"
MODE=techq; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" -; B=$(progress "$I")
check "TC-024 the comment is posted" same "$(progress_count "$I")" 1
check "TC-024 and edited as in GitHub Actions: ✅ spec" line_is "$B" spec '✅ spec (0s)'
check "TC-024 ⏸ on the stage that asks" line_is "$B" techspec '⏸ techspec (0s)'
check "TC-024 no line contains http or actions/runs" nope grep -qE 'http|actions/runs' <<<"$B"

echo "a GitHub Actions run, then a local one"
MODE=""; EXTRA_ENV=(); RUN_ID=1001
I=$(fresh_issue)
run_factory "$I" true --until spec
run_factory "$I" - --until usecases; B=$(progress "$I")
check "TC-025 spec still links to run 1001" linked_to "$B" spec 1001
check "TC-025 usecases, run locally, has no link" line_is "$B" usecases '✅ usecases (0s)'

echo "a --no-push run"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" - --no-push
check "TC-026 the run ends without error" same "$RC" 0
check "TC-026 no comment was created or edited" same "$(event_count "$I")" 0
check "TC-026 no gh call writes a comment" nope grep -qE '^gh api .*(-X|--method) (POST|PATCH).*comments' "$GHLOG"
check "TC-026 the issue has no progress comment" same "$(progress_count "$I")" 0
check "TC-026 nor a stop comment" same "$(stop_count "$I")" 0

echo "GitHub refuses the updates of the comment"
# failure_lines <log>: the log lines saying the progress comment could not be updated
failure_lines() { grep -cE 'progress comment: could not update it \(.+\)$' "$1" || true; }
one_line_each() { [ "$(grep -c 'refused by the test' "$1" || true)" = "$(failure_lines "$1")" ]; }
MODE=""; EXTRA_ENV=()
: >"$PCDIR/refused"; touch "$PCDIR/refuse-edit"
I=$(fresh_issue)
run_factory "$I" - --until usecases; L=$LOG; rm -f "$PCDIR/refuse-edit"
check "TC-027 every edit refused: the run's exit status is 0, as without the refusal" same "$RC" 0
check "TC-027 the stages pass and the state advances" same "$(state_stage "$I")" testcases
check "TC-027 edits were refused" test -s "$PCDIR/refused"
check "TC-027 one log line per failed update" same "$(failure_lines "$L")" "$(grep -c . "$PCDIR/refused")"
check "TC-027 the error appears only on those lines (one line each, no stack trace)" one_line_each "$L"
: >"$PCDIR/refused"; touch "$PCDIR/refuse-create"
I=$(fresh_issue)
run_factory "$I" - --until spec; L=$LOG; rm -f "$PCDIR/refuse-create"
check "TC-027 create refused: exit status 0" same "$RC" 0
check "TC-027 create refused: the state advances" same "$(state_stage "$I")" usecases
check "TC-027 create refused: one log line per failed update" same "$(failure_lines "$L")" "$(grep -c . "$PCDIR/refused")"
check "TC-027 create refused: logged" test "$(failure_lines "$L")" -ge 1
run_factory "$I" - --until usecases; B=$(progress "$I")
check "TC-027 once gh works, the next update brings the comment up to date" up_to_date "$B"
: >"$PCDIR/refused"; touch "$PCDIR/refuse-list"
I=$(fresh_issue)
run_factory "$I" - --until spec; L=$LOG; rm -f "$PCDIR/refuse-list"
check "TC-027 the comment cannot be read (network): exit status 0" same "$RC" 0
check "TC-027 the comment cannot be read: the state advances" same "$(state_stage "$I")" usecases
check "TC-027 the comment cannot be read: one log line per failed update" same "$(failure_lines "$L")" "$(grep -c . "$PCDIR/refused")"
check "TC-027 the comment cannot be read: logged" test "$(failure_lines "$L")" -ge 1
check "TC-027 the comment cannot be read: one line each" one_line_each "$L"

echo "the owner deletes the progress comment between two stages"
MODE=delete; EXTRA_ENV=()
I=$(fresh_issue)
run_factory "$I" - --until testcases; B=$(progress "$I")
first=$(events "$I" create | awk 'NR == 1 {print $4}'); second=$(events "$I" create | awk 'NR == 2 {print $4}')
check "TC-028 the comment was deleted during the run" grep -qx "$first" "$PCDIR/deleted-$I"
check "TC-028 a new progress comment is posted" same "$(event_count "$I" create)" 2
check "TC-028 the issue has one progress comment" same "$(progress_count "$I")" 1
check "TC-028 it is the new one" nonempty_same "$(progress_id "$I")" "$second"
check "TC-028 later updates edit the new one" edits_only "$I" "$second" "$(events "$I" create | awk 'NR == 2 {print $1}')"
check "TC-028 and it is up to date" line_is "$B" testcases '✅ testcases (0s)'

echo "an unknown stage in state.json"
MODE=""; EXTRA_ENV=()
I=$(fresh_issue)
prepare "$I" "{\"issue\": $I, \"stage\": \"nonsense\", \"round\": 0}"
run_factory "$I" -; B=$(progress "$I")
check "TC-029 the run stops as today" test "$RC" != 0
check "TC-029 a first run: no comment, or one without a running stage" same "$(running_count "$B")" 0
I=$(fresh_issue)
run_factory "$I" - --until spec
set_state "$I" '.stage = "nonsense"'
run_factory "$I" -; B=$(progress "$I")
check "TC-029 the run with the unknown stage stops" test "$RC" != 0
check "TC-029 the existing comment shows no 🔄 line" same "$(running_count "$B")" 0
check "TC-029 it is still the only progress comment" same "$(progress_count "$I")" 1

echo "an issue with a stop comment and other comments, but no progress comment"
I=$(fresh_issue)
jq -n '[
  {id: 101, body: "<!-- agent-factory -->\n<!-- factory-stop {\"reason\":\"questions\",\"stage\":\"spec\",\"round\":0} -->\n## Functional questions\n\n1. Which currency?"},
  {id: 102, body: "Euros, please."},
  {id: 103, body: "<!-- agent-factory -->\nAfter 3 review rounds, PR #12 still has blocking findings."}]' >"$PCDIR/comments-$I.json"
cp "$PCDIR/comments-$I.json" "$WORK/comments-$I.before"
MODE=""; EXTRA_ENV=()
run_factory "$I" - --until usecases
check "TC-031 exactly one progress comment is added" same "$(progress_count "$I")" 1
check "TC-031 created once" same "$(event_count "$I" create)" 1
check "TC-031 the other comments are never edited" same "$(comments "$I" | jq -c '[.[] | select(.id <= 103)]')" "$(jq -c . "$WORK/comments-$I.before")"
check "TC-031 every edit is of the progress comment" edits_only "$I" "$(progress_id "$I")"
check "TC-031 and edits happened" test "$(event_count "$I" edit)" -ge 1

# ---- documentation ----
echo "documentation and changelog"
cd "$ROOT"
# The section whose heading names the progress comment, with its subsections.
awk '/^#+ / {l = length($1); if (on && l <= lvl) on = 0; if (!on && tolower($0) ~ /progress comment/) {on = 1; lvl = l}} on' \
  core/docs/WORKFLOW.md >"$WORK/workflow-progress.md"
check "TC-032 core/docs/WORKFLOW.md has a section on the progress comment" test -s "$WORK/workflow-progress.md"
for w in pending running passed failed stopped skipped edited never; do
  check "TC-032 that section says '$w'" grep -qiw "$w" "$WORK/workflow-progress.md"
done
check "TC-032 docs/OPERATING.md tells how to follow a change from its issue" grep -qi 'progress comment' docs/OPERATING.md
check "TC-032 docs/OPERATING.md tells how to find a failure there" grep -qiE 'progress comment.*(fail|❌)|(fail|❌).*progress comment' docs/OPERATING.md
# The "## 0.11.0" section, the release that brought the progress comment (later releases put their sections on top).
awk '/^## / {on = ($0 == "## 0.11.0" || index($0, "## 0.11.0 ") == 1)} on' CHANGELOG.md >"$WORK/changelog-0.11.0.md"
check "TC-032 the changelog's 0.11.0 section mentions the progress comment" grep -qi 'progress comment' "$WORK/changelog-0.11.0.md"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
