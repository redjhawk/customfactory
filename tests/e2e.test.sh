#!/usr/bin/env bash
# End-to-end run of factory.sh, from an issue to the merge, with stub `gh` and `claude` commands.
# Offline: a bare repository is the origin; the stub agent writes what each stage asks for.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT FACTORY_LOG_ATTEMPTS
# The runner of the tests may be GitHub Actions itself: its job summary is not this fixture's.
unset -v GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=${E2E_WORK:-$(mktemp -d)}; [ -n "${E2E_WORK:-}" ] || trap 'pkill -f "^sleep 6[0]$" 2>/dev/null || true; rm -rf "$WORK"' EXIT; mkdir -p "$WORK"
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
nope() { ! "$@"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
# Checks that do not appear count as none at once (no 60-second wait for a CI that this fixture does not have).
export FACTORY_CHECKS_GRACE=0 FACTORY_CHECKS_POLL=0
# A failed fetch of a check's log is tried again at once (no real pause between the attempts).
export FACTORY_LOG_PAUSE=0
# The factory commits; on a machine without a git identity (CI) it must come from the environment.
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# ---- stubs ----
BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; export GHLOG
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHLOG"
# Issue comments, the progress comment's API calls included: kept in $GHLOG.comments as [{id, issue, body}].
comments=$GHLOG.comments; [ -s "$comments" ] || echo '[]' >"$comments"
add_comment() { # add_comment <issue> <body>: prints the new comment as JSON
  local id; id=$(( $(jq 'map(.id) | max // 100' "$comments") + 1 ))
  jq --argjson id "$id" --argjson n "$1" --arg b "$2" '. + [{id: $id, issue: $n, body: $b}]' "$comments" >"$comments.tmp" && mv "$comments.tmp" "$comments"
  jq -cn --argjson id "$id" --arg b "$2" '{id: $id, body: $b}'
}
comment_api='issues/([0-9]+/comments|comments/[0-9]+)( |$)'
if [ "$1" = api ] && [[ "$*" =~ $comment_api ]]; then
  method="" path="" body="" filter=""
  shift
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift ;;
      -F|-f) [ "$2" != body=@- ] || { body=$(cat); method=${method:-POST}; }; shift ;;
      -q|--jq) filter=$2; shift ;;
      -*) ;;
      *) path=$1 ;;
    esac
    shift
  done
  if [[ $path =~ issues/([0-9]+)/comments$ ]]; then
    if [ "${method:-GET}" = GET ]; then out=$(jq -c --argjson n "${BASH_REMATCH[1]}" '[.[] | select(.issue == $n) | {id, body}]' "$comments")
    else out=$(add_comment "${BASH_REMATCH[1]}" "$body"); fi
  elif [[ $path =~ issues/comments/([0-9]+)$ ]]; then
    id=${BASH_REMATCH[1]}
    jq -e --argjson id "$id" 'any(.[]; .id == $id)' "$comments" >/dev/null || { echo "HTTP 404: Not Found" >&2; exit 1; }
    jq --argjson id "$id" --arg b "$body" 'map(if .id == $id then .body = $b else . end)' "$comments" >"$comments.tmp" && mv "$comments.tmp" "$comments"
    out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}')
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; else printf '%s\n' "$out"; fi
  exit 0
fi
case "$1 $2" in
  "repo view") if [[ " $* " == *visibility* ]]; then echo "owner/repo PUBLIC"; else echo owner/repo; fi ;;
  "secret list") printf 'FACTORY_TOKEN\nCLAUDE_CODE_OAUTH_TOKEN\n' ;;
  "issue view")
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      echo '{"number":7,"title":"Add items to the cart","body":"As a shopper I want to add items.","author":{"login":"owner"},"comments":[]}'
    elif [[ " $* " == *" title "* ]]; then echo "Add items to the cart"
    elif [[ " $* " == *" state "* ]]; then cat "$GHLOG.state" 2>/dev/null || echo OPEN
    elif [[ " $* " == *" labels "* ]]; then cat "$GHLOG.labels" 2>/dev/null || true; fi ;;
  "issue comment") body=$(cat); printf '%s\n' "$body" >>"$GHLOG"; add_comment "$3" "$body" >/dev/null ;;
  "pr list") ;;
  "pr create") echo "https://github.com/owner/repo/pull/12" ;;
  "pr view") if [[ " $* " == *headRefOid* ]]; then git rev-parse HEAD; else echo OPEN; fi ;;
  "pr checks")
    # folder $GHLOG.sc: checks.json is served until a check is re-run, after.json once one is
    if [ -d "$GHLOG.sc" ]; then
      if [ -e "$GHLOG.sc/rerun" ] && [ -e "$GHLOG.sc/after.json" ]; then cat "$GHLOG.sc/after.json"; else cat "$GHLOG.sc/checks.json"; fi
    # mode checks: the first call reports a failed lint job, the next ones pass
    elif [ "$(cat "$GHLOG.mode" 2>/dev/null)" = checks ] && [ ! -e "$GHLOG.checked" ]; then
      touch "$GHLOG.checked"
      echo '[{"name":"lint","bucket":"fail","link":"https://github.com/owner/repo/actions/runs/5/job/77"},{"name":"tests","bucket":"pass","link":""}]'
    # mode checks-retry: the first call reports a failed ci job, whose first log fetch fails; the next calls pass
    elif [ "$(cat "$GHLOG.mode" 2>/dev/null)" = checks-retry ] && [ ! -e "$GHLOG.checked" ]; then
      touch "$GHLOG.checked"
      echo '[{"name":"ci","bucket":"fail","link":"https://github.com/owner/repo/actions/runs/5/job/78"}]'
    else echo '[{"name":"lint","bucket":"pass","link":""}]'; fi ;;
  "api repos/owner/repo/actions/jobs/77/logs") printf '2026-11-28T10:00:00.0000000Z ##[group]Run lint\n2026-11-28T10:00:01.0000000Z src/cart.txt:1: trailing whitespace\n' ;;
  "api repos/owner/repo/actions/jobs/78/logs")
    if [ ! -e "$GHLOG.fetched78" ]; then touch "$GHLOG.fetched78"; echo 'HTTP 502: Bad Gateway' >&2; exit 1; fi
    printf '2026-11-28T10:00:01.0000000Z FAIL test_cart: expected 1 item, got 0\n' ;;
  "api repos/owner/repo/actions/jobs/"*) job=${2#repos/owner/repo/actions/jobs/}; cat "$GHLOG.sc/log.${job%%/*}" 2>/dev/null || true ;;
  "run rerun") [ ! -d "$GHLOG.sc" ] || touch "$GHLOG.sc/rerun" ;;
  "pr merge"|"pr comment"|"api repos/owner/repo/pulls/12/reviews"|"label create"|"issue edit") cat >/dev/null 2>&1 || true ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent: finds its stage in the prompt and writes what the stage produces.
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
out=$(sed -n 's/^- Write your \(findings\|decisions\|report\|summary\) to \(.*\)$/\2/p' <<<"$prompt" | head -1)
mode=$(cat "$GHLOG.mode" 2>/dev/null)
# E2E_SNAP: before it works, each agent keeps the progress comment as the owner sees it then ($GHLOG.snap-<stage>-<k>).
if [ -n "${E2E_SNAP:-}" ]; then
  for s in spec:'## Functional specifier' tests:'## Test author' implement:'## Developer'; do
    [[ "$prompt" == *"${s#*:}"* ]] || continue
    k=1; while [ -e "$GHLOG.snap-${s%%:*}-$k" ]; do k=$((k + 1)); done
    jq -r '[.[] | select(.body | split("\n") | (.[0] == "<!-- agent-factory -->") and ((.[1] // "") | startswith("<!-- factory-progress ")))] | last | .body // ""' \
      "$GHLOG.comments" >"$GHLOG.snap-${s%%:*}-$k" 2>/dev/null || true
  done
fi
# mode placeholders: as Claude Code's sandbox does, every agent leaves empty read-only files in the worktree.
if [ "$mode" = placeholders ]; then
  for p in package.json .env sub/.bashrc; do mkdir -p "$(dirname "$p")"; [ -e "$p" ] || { : >"$p" && chmod 444 "$p"; } 2>/dev/null; done
fi
case "$prompt" in
  *"## Functional specifier"*)
    [ "$mode" != notrunnable ] || printf '%s\n' "$prompt" >"$GHLOG.spec"
    if [ "$mode" = spec-issue ] && [ ! -e "$GHLOG.state" ]; then printf 'Category: issue\nThe cart this request extends is built by #13, not on main yet.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    if [ "$mode" = decline ]; then echo "Crosses SCOPE.md: payments are out of scope." >"$change/declined.md"; echo '{"result":"declined"}'; exit 0; fi
    mkdir -p docs/specifications/cart
    printf '# Cart\n\n| FR-CART-001 | The shopper adds an item; the cart shows it. |\n' >docs/specifications/cart/functional.md
    echo "**Cart**: the items a shopper chose." >docs/GLOSSARY.md
    case "$prompt" in *"verify stage is enabled"*) printf '1. Add an item → the cart shows it\n' >"$change/feature-path.md" ;; esac ;;
  *"## Use-case writer"*)
    mkdir -p docs/use-cases/cart; echo "UC-CART-001 covers FR-CART-001" >docs/use-cases/cart/UC-CART-001-add.md
    echo "sneaky" >>docs/GLOSSARY.md ;;   # not the single writer: the factory puts it back
  *"## Test designer"*) printf '| TC-001 | FR-CART-001 | unit | Given an empty cart, When add, Then 1 item |\n' >"$change/testcases.md" ;;
  *"## Technical specifier"*)
    # modes conflict* reqdel* (#112): a technical specification with requirement lines
    case "$mode" in
      conflict*|reqdel*) printf '# Cart: technical\n\n- TS-CART-005: Store items in memory.\n- TS-CART-006: Log with pino.\n' >docs/specifications/cart/technical.md ;;
      *) echo "technical" >docs/specifications/cart/technical.md ;;
    esac ;;
  *"## Test author"*)
    if [ "$mode" = testsfail ]; then echo '{"result":"no tests"}'; exit 0; fi
    if [ "$mode" = tests-issue ] && [ ! -e "$GHLOG.state" ]; then printf 'Category: issue\nEvery test case enrols a device with code that only #12 builds.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    printf '# TC-001 the cart shows the added item\ngrep -q implemented src/cart.txt\n' >src/cart.test.sh ;;
  *"## Developer"*)
    printf '%s\n=====\n' "$prompt" >>"$GHLOG.dev"
    if [ "$mode" = download ]; then printf 'Category: environment\nLeaflet 1.9.4 cannot be downloaded: curl https://registry.npmjs.org/leaflet/-/leaflet-1.9.4.tgz was refused (no network).\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    if [ "$mode" = dependency ]; then printf 'Category: dependency\nThe cart needs a money library (decimal.js 10) for FR-CART-001.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    # modes of #112: a conflict report (conflict-edit also deletes TS-CART-006 first; conflict-case writes the category
    # in other cases with a trailing space; conflict-edit5 deletes the TS-CART-005 line first), an unknown category, and a
    # developer who deletes TS-CART-006 on its first attempt only (reqdel-once) or on every attempt (reqdel-always)
    case "$mode" in
      conflict|conflict-edit|conflict-case|conflict-edit5)
        [ "$mode" != conflict-edit ] || sed -i '/TS-CART-006/d' docs/specifications/cart/technical.md
        [ "$mode" != conflict-edit5 ] || sed -i '/TS-CART-005/d' docs/specifications/cart/technical.md
        category='Category: conflict'; [ "$mode" != conflict-case ] || category='category: CONFLICT '
        printf '%s\nTS-CART-006 needs pino\nAGENTS.md: No dependencies\n' "$category" >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0 ;;
      whatever) printf 'Category: whatever\nSomething odd happened.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0 ;;
      reqdel-always) sed -i '/TS-CART-006/d' docs/specifications/cart/technical.md ;;
      reqdel-once)
        if [[ "$prompt" == *"Attempt 1 of"* ]]; then sed -i '/TS-CART-006/d' docs/specifications/cart/technical.md
        else printf '# Cart: technical\n\n- TS-CART-005: Store items in memory.\n- TS-CART-006: Log with pino.\n' >docs/specifications/cart/technical.md; fi ;;
    esac
    echo implemented >src/cart.txt
    if [ -f "$change/../../../.verify-scenario" ]; then mkdir -p db/migrations; echo 'ALTER TABLE cart ADD COLUMN qty int;' >db/migrations/002.sql; fi ;;
  *"## Live-system verifier"*)
    if [ "$mode" = notrunnable ]; then echo '{"steps":[{"step":"Add an item","status":"pass","observed":"1 item"},{"step":"Restart the shop","status":"not-runnable","observed":"needs a restart; only curl is allowed"}],"findings":[]}' >"$out"; exit 0; fi
    n=$(cat "$GHLOG.verify" 2>/dev/null || echo 0); echo $((n + 1)) >"$GHLOG.verify"
    if [ "$n" = 0 ]; then echo '{"steps":[{"step":"Add an item","status":"fail","observed":"the cart stays empty"}],"findings":[]}' >"$out"
    else echo '{"steps":[{"step":"Add an item","status":"pass","observed":"1 item"}],"findings":[]}' >"$out"; fi ;;
  *"spec axis"*)
    if [ "$mode" = limit ]; then echo "You've hit your session limit · resets 11:10pm (UTC)"; exit 1; fi
    # As seen with Claude Code 2.1.332: exit status 0, the limit in an error result.
    if [ "$mode" = maxturns ]; then echo '{"type":"result","subtype":"error_max_turns","is_error":true,"num_turns":150,"result":""}'; exit 0; fi
    if [ "$mode" = limit-json ]; then echo '{"is_error":true,"result":"You'"'"'ve hit your 5-hour limit · resets 4:40pm (UTC)","api_error_status":429}'; exit 0; fi
    echo '[]' >"$out" ;;
  *"standards axis"*)
    # mode nowrite: the first attempt's write is refused, and its answer has no JSON block
    if [ "$mode" = nowrite ] && [ ! -e "$GHLOG.nowrite" ]; then
      touch "$GHLOG.nowrite"; printf '%s\n' "$prompt" >"$GHLOG.nowrite"
      echo '{"result":"The write was refused. Findings: 1. name it better","permission_denials":[]}'; exit 0
    fi
    printf '%s\n' "$prompt" >"$GHLOG.reviewer"
    echo '[{"file":"src/cart.txt","line":1,"category":"nit","body":"name it better"}]' >"$out" ;;
  *"## Review triage"*)
    review=$(sed -n 's/^- Review to triage: //p' <<<"$prompt" | head -1)
    if [ "$mode" = testfix ] && [ ! -e "$GHLOG.testfix" ]; then
      touch "$GHLOG.testfix"
      jq '[.[] | {id, blocking: true, fix: "tests", reason: "no test proves the total"}]' "$review" >"$out"
    else
      jq '[.[] | {id, blocking: false, reason: "style", followup: "note", title: "", todo: ("rename it" + ("x" * 80) + " then the rest  ")}]' "$review" >"$out"
    fi ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

# ---- repository ----
git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/src"; cd "$R"
G init -q -b main; echo base >src/base.txt
mkdir -p .agents/skills/shop-style; printf -- '---\nname: shop-style\ndescription: How the shop writes code.\n---\nTabs.\n' >.agents/skills/shop-style/SKILL.md
G add -A; G commit -q -m init
G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
FACTORY_REQUIRED_TOOLS=()
project_tests() { local t; for t in src/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done; }
EOF
G add -A; G commit -q -m factory; G push -q origin main

echo "a run from the issue to the merge"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run.log" 2>&1; then ok "the run ends without error"
else ko "the run ends without error"; tail -40 "$WORK/run.log"; fi
G fetch -q origin
last=$(git log --all --format=%H -1 --grep='#12 merged')
change=$(git ls-tree -r --name-only "$last" -- docs/changes | grep state.json || true)
check "the state reaches done" bash -c "git show '$last:$change' | jq -e '.stage == \"done\"'"
check "every stage left a commit" bash -c "for s in 'docs(spec)' 'docs(use-cases)' 'docs(test-cases)' 'docs(tech)' 'test: failing tests' 'feat: implement' 'review round 1' 'triage round 1'; do git log --all --format=%s | grep -qF \"\$s\" || exit 1; done"
check "the tests were locked at the red commit" bash -c "git show '$last:$(dirname "$change")/tests.lock' | grep -q src/cart.test.sh"
check "the spec stage wrote the glossary" bash -c "git show '$last:docs/GLOSSARY.md' | grep -q Cart"
check "another stage could not change it" bash -c "! git show '$last:docs/GLOSSARY.md' | grep -q sneaky"
check "a first review reads the whole pull request" nope grep -q 'Review round' "$GHLOG.reviewer"
check "the reviews of both axes were merged" bash -c "git show '$last:$(dirname "$change")/review-r1.json' | jq -e '.[0].id == \"R1-01\" and .[0].axis == \"standards\"'"
check "a note went to followups.md without an issue" bash -c "git show '$last:$(dirname "$change")/followups.md' | grep -q '^## R1-01' && ! grep -q 'issue create' '$GHLOG'"
check "the pull request states the door" grep -q 'Door:\*\* two-way' "$GHLOG"
check "the pull request was merged" grep -q '^gh pr merge 12' "$GHLOG"

echo "the project's own checks fail on the pull request"
echo checks >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.checked"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run ends without error"
else ko "the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode" "$GHLOG.checked"
check "TC-031 a failed check sends the change back to implementation, once" test "$(git log --all --grep="Refs: #$I\$" --format=%s | grep -c 'the checks of #12 fail, back to implementation')" = 1
check "TC-031 with the check's log as the blocking finding" bash -c "git log --all -p --format= -- 'docs/changes/*issue-$I-*/blocking.md' | grep -q 'trailing whitespace'"
check "TC-031 and the change is merged once the checks pass" grep -q '^gh pr merge 12' "$GHLOG"
last10=$(git log --all --format=%H -1 --grep='#12 merged' --grep="Refs: #$I\$" --all-match)
check "TC-031 the failed-checks return counter is 1" bash -c "git show '$last10:$(git ls-tree -r --name-only "$last10" -- docs/changes | grep "issue-$I-.*/state.json")' | jq -e '.checks_returns == 1'"
# Every commit of every run, not only the branch heads: a run's branch is gone once it is merged.
trailing=$(for c in $(git log --all --format=%H -- docs/changes); do git grep -nE '[[:space:]]$' "$c" -- docs/changes || true; done)
check "no file the factory writes ends a line with whitespace (a project's lint would fail)" test -z "$trailing"

echo "#180 the log of a failed check is fetched again after a transient error"
echo checks-retry >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.checked" "$GHLOG.fetched78"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "#180 TC-025 the run ends without error"
else ko "#180 TC-025 the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode" "$GHLOG.checked" "$GHLOG.fetched78"
check "#180 TC-025 the log was fetched a second time" test "$(grep -c '^gh api repos/owner/repo/actions/jobs/78/logs' "$GHLOG")" = 2
check "#180 TC-025 the change goes back to implementation once" test "$(git log --all --grep="Refs: #$I\$" --format=%s | grep -c 'the checks of #12 fail, back to implementation')" = 1
check "#180 TC-025 with the log of the second attempt as the blocking finding" bash -c "git log --all -p --format= -- 'docs/changes/*issue-$I-*/blocking.md' | grep -q 'FAIL test_cart: expected 1 item, got 0'"
check "#180 TC-025 and the change is merged once the checks pass" grep -q '^gh pr merge 12' "$GHLOG"
check "#180 TC-025 the run's log has one attempt line, for ci, attempt 1, with its error" \
  test "$(grep -E 'attempt 1([^0-9]|$)' "$WORK/run$I.log" | grep -wF ci | grep -cF 'HTTP 502: Bad Gateway' || true)" = 1
check "#180 TC-025 and no other" test "$(grep -E 'attempt [0-9]+' "$WORK/run$I.log" | grep -cF 'HTTP 502' || true)" = 1

echo "#242 invalid log retry settings fall back to their defaults in a whole run"
echo checks-retry >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.checked" "$GHLOG.fetched78"
# A `sleep` stub on this run's PATH only records each pause in $WORK/sleeps242 without waiting (the default is 10 s).
mkdir -p "$WORK/bin242"; : >"$WORK/sleeps242"
printf '#!/bin/sh\necho "$1" >>"%s"\nexit 0\n' "$WORK/sleeps242" >"$WORK/bin242/sleep"; chmod +x "$WORK/bin242/sleep"
I=$(fresh_issue)
if PATH="$WORK/bin242:$PATH" FACTORY_LOG_ATTEMPTS=abc FACTORY_LOG_PAUSE=abc FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 \
  .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "TC-127 the run ends without error"
else ko "TC-127 the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode" "$GHLOG.checked" "$GHLOG.fetched78"
check "TC-127 the log was fetched a second time" test "$(grep -c '^gh api repos/owner/repo/actions/jobs/78/logs' "$GHLOG")" = 2
check "TC-127 after the default first pause of 10 seconds" grep -qx 10 "$WORK/sleeps242"
check "TC-127 the change goes back to implementation once" test "$(git log --all --grep="Refs: #$I\$" --format=%s | grep -c 'the checks of #12 fail, back to implementation')" = 1
check "TC-127 with the log of the second attempt as the blocking finding" bash -c "git log --all -p --format= -- 'docs/changes/*issue-$I-*/blocking.md' | grep -q 'FAIL test_cart: expected 1 item, got 0'"
check "TC-127 and the change is merged once the checks pass" grep -q '^gh pr merge 12' "$GHLOG"
check "TC-127 the run's log has one attempt line, with HTTP 502" test "$(grep -E 'attempt [0-9]+' "$WORK/run$I.log" | grep -cF 'HTTP 502' || true)" = 1
check "TC-127 no comment says the log was empty" nope grep -qF 'the log was empty' "$GHLOG"

# state_of <issue>: the run state on the change's branch in the origin
state_of() { G fetch -q origin; git show "origin/ai-dev/issue-$1:$(git ls-tree -r --name-only "origin/ai-dev/issue-$1" -- docs/changes | grep "issue-$1-.*/state.json")"; }
LIMIT_CHECKS='[{"name":"ci","bucket":"fail","state":"FAILURE","link":"https://github.com/owner/repo/actions/runs/60/job/601"},{"name":"lint","bucket":"cancel","state":"CANCELLED","link":"https://github.com/owner/repo/actions/runs/61/job/611"},{"name":"docs","bucket":"pass","state":"SUCCESS","link":"https://github.com/owner/repo/actions/runs/62/job/621"}]'
PASSING_CHECKS='[{"name":"ci","bucket":"pass","state":"SUCCESS","link":"https://github.com/owner/repo/actions/runs/60/job/602"},{"name":"lint","bucket":"pass","state":"SUCCESS","link":"https://github.com/owner/repo/actions/runs/61/job/612"},{"name":"docs","bucket":"pass","state":"SUCCESS","link":"https://github.com/owner/repo/actions/runs/62/job/621"}]'

echo "a check stopped by the usage limit, relaunched after the reset"
rm -rf "$GHLOG.sc"; mkdir -p "$GHLOG.sc"; : >"$GHLOG"
printf "Run evals\nYou've hit your 5-hour limit · resets 4:40pm (UTC)\nexit 2\n" >"$GHLOG.sc/log.601"
echo "$LIMIT_CHECKS" >"$GHLOG.sc/checks.json"; echo "$PASSING_CHECKS" >"$GHLOG.sc/after.json"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "TC-012 the run stops without error"
else ko "TC-012 the run stops without error"; tail -30 "$WORK/run$I.log"; fi
check "TC-012 it stops at the merge stage as a usage limit" grep -q '"reason":"usage-limit","stage":"merge"' "$GHLOG"
check "TC-013 labelled factory:waiting-limit" grep -qE "^gh issue edit $I .*--add-label factory:waiting-limit" "$GHLOG"
check "TC-013 the run state stays merge, not implement" test "$(state_of "$I" | jq -r .stage)" = merge
check "TC-012 nothing went back to implementation" bash -c "! git log --all --grep='Refs: #$I\$' --format=%s | grep -q 'back to implementation'"
# The supervisor's relaunch after the reset runs the same command; the issue still carries the waiting-limit label.
echo factory:waiting-limit >"$GHLOG.labels"; : >"$GHLOG"; rm -f "$GHLOG.sc/rerun"
if FACTORY_LOG_DIR=$WORK/logs${I}b FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run${I}b.log" 2>&1; then ok "TC-012 the relaunched run ends without error"
else ko "TC-012 the relaunched run ends without error"; tail -30 "$WORK/run${I}b.log"; fi
rm -f "$GHLOG.labels"
check "TC-013 the waiting-limit label is removed" grep -qE "^gh issue edit $I .*--remove-label factory:waiting-limit" "$GHLOG"
check "TC-012 it resumes at the merge stage: no agent runs again" nope grep -qE 'agent [a-z-]+ \(' "$WORK/run${I}b.log"
check "TC-012 the failed check is re-run" grep -qE '^gh run rerun 60( |$)' "$GHLOG"
check "TC-012 the cancelled check is re-run" grep -qE '^gh run rerun 61( |$)' "$GHLOG"
check "TC-012 the passed check is not" nope grep -qE '^gh run rerun 62( |$)' "$GHLOG"
check "TC-012 and with both passing the change is merged" grep -q '^gh pr merge 12' "$GHLOG"

echo "a failed check whose log cannot be read, then the owner's answer"
rm -rf "$GHLOG.sc"; mkdir -p "$GHLOG.sc"; : >"$GHLOG"
: >"$GHLOG.sc/log.631"
echo '[{"name":"e2e","bucket":"fail","state":"FAILURE","link":"https://github.com/owner/repo/actions/runs/63/job/631"}]' >"$GHLOG.sc/checks.json"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "TC-024 the run stops without error"
else ko "TC-024 the run stops without error"; tail -30 "$WORK/run$I.log"; fi
check "TC-024 it stops for the owner at the merge stage" grep -q '"reason":"checks","stage":"merge"' "$GHLOG"
echo '[{"name":"e2e","bucket":"pass","state":"SUCCESS","link":"https://github.com/owner/repo/actions/runs/63/job/632"}]' >"$GHLOG.sc/checks.json"; : >"$GHLOG"
if FACTORY_LOG_DIR=$WORK/logs${I}b FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run${I}b.log" 2>&1; then ok "TC-024 the run started by the answer ends without error"
else ko "TC-024 the run started by the answer ends without error"; tail -30 "$WORK/run${I}b.log"; fi
check "TC-024 it reads the checks again" grep -q '^gh pr checks' "$GHLOG"
check "TC-024 and with the check passing the change is merged" grep -q '^gh pr merge 12' "$GHLOG"
rm -rf "$GHLOG.sc"

echo "a blocking finding about the tests"
echo testfix >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.testfix" "$GHLOG.dev" "$GHLOG.reviewer"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run ends without error"
else ko "the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode" "$GHLOG.testfix"
check "it goes back to the tests stage, not to the developer" grep -q 'blocking findings about the tests return to the tests stage' <(git log --all --format=%s)
check "the tests are written and locked again" test "$(git log --all --format=%s | grep -c "test: failing tests for #$I")" -ge 2
check "and the change is merged afterwards" grep -q '^gh pr merge 12' "$GHLOG"
check "the second review reads the changes since the first" grep -qE 'Review round 2\. Round 1 reviewed the pull request up to [0-9a-f]{40}' "$GHLOG.reviewer"
check "with the first round's findings and triage" grep -q 'review-r1.json and triage-r1.json' "$GHLOG.reviewer"
check "the developer is pointed at the earlier implementation after the reset" grep -q 'An earlier implementation of this change is in commit' "$GHLOG.dev"
check "the project's skills reach the agents' prompts (a config.sh that leaves every skill setting unset)" grep -qF '.agents/skills/shop-style/SKILL.md' "$GHLOG.dev"

echo "a small change (label factory:small)"
echo factory:small >"$GHLOG.labels"; : >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run ends without error"
else ko "the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.labels"
check "it writes no use cases" nope grep -q 'agent usecases' "$WORK/run$I.log"
check "and no technical specification" nope grep -q 'agent techspec' "$WORK/run$I.log"
check "but the test cases, the tests and the code" bash -c "grep -q 'agent testcases' '$WORK/run$I.log' && grep -q 'agent tests' '$WORK/run$I.log' && grep -q 'agent implement' '$WORK/run$I.log'"
check "and is merged" grep -q '^gh pr merge 12' "$GHLOG"
check "the stage labels never take the label away (a resumed run reads it again)" nope grep -q 'remove-label factory:small' "$GHLOG"
check "a change without the label writes both" bash -c "grep -q 'agent usecases' '$WORK/run.log' && grep -q 'agent techspec' '$WORK/run.log'"

echo "a reviewer whose write is refused runs again"
echo nowrite >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.nowrite" "$GHLOG.reviewer"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run ends without error"
else ko "the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode"
check "every agent runs with the default effort, medium" bash -c "grep -q 'agent implement (code, claude-opus-5-5, effort medium)' '$WORK/run$I.log' && ! grep -E 'agent .*effort' '$WORK/run$I.log' | grep -qv 'effort medium'"
check "each agent runs on its default model" bash -c "grep -q 'agent implement (code, claude-opus-5-5,' '$WORK/run$I.log' && grep -q 'agent usecases (docs, claude-sonnet-5-5,' '$WORK/run$I.log'"
check "the reviewer that wrote nothing runs a second time" grep -q 'review-standards wrote no JSON array: attempt 2 of 2' "$WORK/run$I.log"
check "told that the previous attempt left nothing" grep -q 'the previous attempt left no JSON array' "$GHLOG.reviewer"
check "and the change is merged" grep -q '^gh pr merge 12' "$GHLOG"
rm -f "$GHLOG.nowrite" "$GHLOG.reviewer"

echo "sandbox placeholders left by every agent"
echo placeholders >"$GHLOG.mode"; : >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "TC-016 the run ends without error"
else ko "TC-016 the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode"
leaked=$(for c in $(git log --all --grep="Refs: #$I\$" --format=%H); do git ls-tree -r --name-only "$c" | grep -xE 'package\.json|\.env|sub/\.bashrc' || true; done | sort -u)
check "TC-016 no commit of any stage holds a placeholder" test -z "$leaked"
check "TC-016 every stage committed" bash -c "for s in 'docs(spec)' 'docs(use-cases)' 'docs(test-cases)' 'docs(tech)' 'test: failing tests' 'feat: implement' 'review round 1' 'triage round 1'; do git log --all --grep='Refs: #$I\$' --format=%s | grep -qF \"\$s\" || exit 1; done"
check "TC-016 no sensitive-file or dependency stop" nope grep -q '"reason":"sensitive"' "$GHLOG"
check "TC-016 and the change is merged" grep -q '^gh pr merge 12' "$GHLOG"
check "TC-016 the log names each removed placeholder" bash -c "for p in 'package\.json' '\.env' 'sub/\.bashrc'; do grep -qE \"placeholder.* \$p\$\" '$WORK/run$I.log' || exit 1; done"
git reset -q --hard; git clean -fdq

echo "the progress comment of an issue, from its label to the merge (#87)"
# The issue of this scenario, a fresh one (it ran on issue 60 before #128, as did a scenario of tests/checks.test.sh).
ISSUE_PROGRESS=$(fresh_issue)
# progress60: the progress comment of the scenario's issue now. pc_*: read a body as the owner does (stage lines, links removed).
progress60() { jq -r --argjson n "$ISSUE_PROGRESS" '[.[] | select(.issue == $n) | select(.body | split("\n") | (.[0] == "<!-- agent-factory -->") and ((.[1] // "") | startswith("<!-- factory-progress ")))] | .[-1].body // ""' "$GHLOG.comments"; }
progress60_count() { jq --argjson n "$ISSUE_PROGRESS" '[.[] | select(.issue == $n) | select(.body | split("\n") | (.[1] // "") | startswith("<!-- factory-progress "))] | length' "$GHLOG.comments"; }
pc_lines() { printf '%s\n' "$1" | sed 's/[[:space:]]*$//' | grep -E '^(⬜|🔄|✅|❌|⏸|~~)' || true; }
pc_unlinked() { pc_lines "$1" | sed -E 's/\[([a-z]+)\]\([^)]*\)/\1/g'; }
pc_has() { pc_unlinked "$1" | grep -qxF -- "$2"; }
# pc_start_ok <body>: spec running, every other stage pending, verify struck through (no project_start here)
pc_start_ok() {
  local l n=0; while IFS= read -r l; do
    n=$((n + 1))
    case $l in '🔄 **spec** attempt 1 · round 1'|'~~verify~~ no system to verify'|'⬜ '[a-z]*) ;; *) return 1 ;; esac
  done < <(pc_unlinked "$1")
  [ "$n" = 11 ] && pc_has "$1" '🔄 **spec** attempt 1 · round 1'
}
pc_linked() { pc_lines "$1" | grep -qE "^(✅|❌|🔄 \*\*) ?\[$2\]\(https://github\.com/acme/app/actions/runs/$3([^0-9)][^)]*)?\)"; }
pc_all_linked() { local b=$1 run=$2 s; shift 2; for s in "$@"; do pc_linked "$b" "$s" "$run" || return 1; done; }
pc_done() { local l; l=$(pc_lines "$1"); [ -n "$l" ] && ! grep -qvE '^(✅ |~~[a-z]+~~ .+)' <<<"$l"; }
# The clock (FACTORY_CLOCK, #88) never moves here: every finished stage line reads a duration of (0s).
echo 1800000000 >"$WORK/clock60"
gha60=(env -u GITHUB_STEP_SUMMARY E2E_SNAP=1 GITHUB_ACTIONS=true GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=acme/app FACTORY_SECURITY=0 FACTORY_CLOCK="$WORK/clock60")
echo testsfail >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG".snap-*
if "${gha60[@]}" GITHUB_RUN_ID=2001 FACTORY_LOG_DIR="$WORK/logs$ISSUE_PROGRESS" .factory/core/bin/factory run "$ISSUE_PROGRESS" >"$WORK/run$ISSUE_PROGRESS.log" 2>&1; then ok "TC-034 the first run stops without error"
else ko "TC-034 the first run stops without error"; tail -30 "$WORK/run$ISSUE_PROGRESS.log"; fi
git reset -q --hard; git clean -fdq; rm -f "$GHLOG.mode"
first60=$(progress60)
check "TC-034 at the start: spec 🔄, the rest ⬜ (verify struck through: no system to verify)" pc_start_ok "$(cat "$GHLOG.snap-spec-1" 2>/dev/null)"
check "TC-034 later, the same comment shows the passed stages ✅, linked to the run" \
  pc_all_linked "$(cat "$GHLOG.snap-tests-1" 2>/dev/null)" 2001 spec usecases testcases techspec
check "TC-034 the failed gate: ❌ tests (0s) gate failed" pc_has "$first60" '❌ tests (0s) gate failed'
check "TC-034 with the gate's output in a closed block" bash -c 'grep -q "^<details>" <<<"$1" && ! grep -qE "<details[^>]*open" <<<"$1"' _ "$first60"
check "TC-034 and the stop comment, as before" jq -e --argjson n "$ISSUE_PROGRESS" 'any(.[]; .issue == $n and (.body | contains("<!-- factory-stop {\"reason\":\"gate\"")))' "$GHLOG.comments"
if "${gha60[@]}" GITHUB_RUN_ID=2002 FACTORY_LOG_DIR="$WORK/logs${ISSUE_PROGRESS}b" .factory/core/bin/factory run "$ISSUE_PROGRESS" >"$WORK/run${ISSUE_PROGRESS}b.log" 2>&1; then ok "TC-034 the second run resumes and ends without error"
else ko "TC-034 the second run resumes and ends without error"; tail -30 "$WORK/run${ISSUE_PROGRESS}b.log"; fi
last60=$(progress60)
check "TC-034 the change is merged" grep -q '^gh pr merge 12' "$GHLOG"
check "TC-034 one progress comment throughout" test "$(progress60_count)" = 1
check "TC-034 at the end, every stage that ran is ✅ (or struck through), none running" pc_done "$last60"
check "TC-034 the stages of the first run link to it" pc_all_linked "$last60" 2001 spec usecases testcases techspec
check "TC-034 the stages of the second run link to it" pc_all_linked "$last60" 2002 tests implement pr review triage merge

echo "verify on the running system, and a one-way door"
G switch -q main
cat >>.factory/config.sh <<'EOF2'
# E2E_DAEMON: a system that project_start starts outside its own process group and leaves running, as
# docker compose up -d does; only project_stop can stop it.
project_start() {
  if [ -n "${E2E_DAEMON:-}" ]; then setsid sleep 62 </dev/null >/dev/null 2>&1 & echo $! >"$E2E_DAEMON/pid"; return 0; fi
  echo started; sleep 60
}
project_ready() { [ -z "${E2E_DAEMON:-}" ] || [ -s "$E2E_DAEMON/pid" ]; }
project_stop() { [ -z "${E2E_DAEMON:-}" ] || { kill "$(cat "$E2E_DAEMON/pid")"; echo stopped >"$E2E_DAEMON/stopped"; }; }
EOF2
touch .verify-scenario; G add -A; G commit -q -m verify; G push -q origin main
: >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run stops without error"
else ko "the run stops without error"; tail -40 "$WORK/run$I.log"; fi
check "the spec stage wrote a feature path" bash -c "git ls-files docs/changes | grep -q 'issue-$I-.*/feature-path.md'"
check "a failed feature path went back to implementation" grep -q 'feature path fails, back to implementation' <(git log --format=%s)
check "the second verify passed" grep -q "test(verify): feature path passes for #$I" <(git log --format=%s)
left=$(pgrep -fx 'sleep 6[0]' || true); check "the system was stopped after verify" test -z "$left"; [ -z "$left" ] || echo "       left: $left"
check "the migration stops the merge for a human" grep -q '"reason":"one-way"' "$GHLOG"
check "nothing was merged" bash -c "! grep -q '^gh pr merge' '$GHLOG'"

echo "a one-way door whose checks fail"
echo checks >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.checked"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run stops without error"
else ko "the run stops without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode" "$GHLOG.checked"
check "the failed check goes back to implementation before any human stop" bash -c "git log --all --grep='Refs: #$I\$' --format=%s | grep -q 'the checks of #12 fail, back to implementation'"
check "the human merge is asked for only once the checks pass" grep -q '"reason":"one-way"' "$GHLOG"
check "and its message says the checks pass" grep -q 'is ready and its checks pass' "$GHLOG"

echo "a feature path step the verifier cannot run"
echo notrunnable >"$GHLOG.mode"; : >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run stops without error"
else ko "the run stops without error"; tail -30 "$WORK/run$I.log"; fi
check "the spec stage is told what the verifier can run" grep -q 'cannot restart or reconfigure the system' "$GHLOG.spec"
check "it stops for the owner at verify, naming the feature path" grep -q '"reason":"feature-path","stage":"verify"' "$GHLOG"
check "never back to implementation" bash -c "! git log --all --grep='Refs: #$I\$' --format=%s | grep -q 'back to implementation'"
rm -f "$GHLOG.mode" "$GHLOG.spec"

echo "a system that starts in the background"
mkdir -p "$WORK/daemon"; : >"$GHLOG"
I=$(fresh_issue)
if E2E_DAEMON=$WORK/daemon FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run goes on"
else ko "the run goes on"; tail -30 "$WORK/run$I.log"; fi
check "verify ran against it" grep -q "test(verify): feature path passes for #$I" <(git log --all --format=%s)
check "project_stop stopped it" test -s "$WORK/daemon/stopped"
left=$(pgrep -fx 'sleep 6[2]' || true); check "nothing of it is left" test -z "$left"

echo "a usage limit during the parallel review"
echo limit >"$GHLOG.mode"; : >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ko "the run ends with an error"; else ok "the run ends with an error"; fi
rm -f "$GHLOG.mode"
check "it is reported as a usage limit, so the supervisor waits for the reset" grep -q '"reason":"usage-limit","stage":"review"' "$GHLOG"
check "with the reset time" grep -q '"resets_at":"' "$GHLOG"
# A run that dies mid-stage leaves its work uncommitted (on a runner, the checkout dies with it): start clean.
git reset -q --hard; git clean -fdq
echo limit-json >"$GHLOG.mode"; : >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ko "an error result with exit status 0 ends the run too"; else ok "an error result with exit status 0 ends the run too"; fi
rm -f "$GHLOG.mode"
check "as a usage limit (a 5-hour limit, seen in practice)" grep -q '"reason":"usage-limit","stage":"review"' "$GHLOG"

echo "an agent that reaches its turn limit"
git reset -q --hard; git clean -fdq
echo maxturns >"$GHLOG.mode"; : >"$GHLOG"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ko "the run stops"; else ok "the run stops"; fi
rm -f "$GHLOG.mode"
check "for the owner, not as an error the supervisor retries" grep -q '"reason":"agent-limit","stage":"review"' "$GHLOG"
check "naming the limit and what to do" bash -c "grep -q 'reached its turn limit (150 turns, FACTORY_MAX_TURNS)' '$GHLOG' && grep -q 'Split the issue into smaller ones' '$GHLOG'"
check "labelled needs-input" grep -q "issue edit $I .*--add-label factory:needs-input" "$GHLOG"

echo "an unknown stage in state.json"
I=$(fresh_issue)
G switch -q -c "ai-dev/issue-$I" main
mkdir -p "docs/changes/2026-01-01-0000-issue-$I-x"; echo "{\"issue\": $I, \"stage\": \"deploy\", \"round\": 0}" >"docs/changes/2026-01-01-0000-issue-$I-x/state.json"
G add -A; G commit -q -m "state from elsewhere"; G push -q origin "ai-dev/issue-$I"; G switch -q main; G branch -q -D "ai-dev/issue-$I"
: >"$GHLOG"
if FACTORY_LOG_DIR=$WORK/logs$I .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ko "the run fails"; else ok "the run fails"; fi
check "and says which stage and how to fix it" grep -q "records the stage 'deploy', which this version of the factory does not have" "$GHLOG"

echo "stops that only the owner can resolve"
for mode in decline dependency download; do
  echo "$mode" >"$GHLOG.mode"; : >"$GHLOG"
  n=$(fresh_issue)
  if FACTORY_LOG_DIR=$WORK/logs$n FACTORY_SECURITY=0 .factory/core/bin/factory run "$n" >"$WORK/run$n.log" 2>&1; then ok "a $mode stop ends the run without error"
  else ko "a $mode stop ends the run without error"; tail -20 "$WORK/run$n.log"; fi
  cp "$GHLOG" "$WORK/gh-$mode.log"
done
rm -f "$GHLOG.mode"
check "a declined request stops at spec, for the owner" grep -q '"reason":"declined","stage":"spec"' "$WORK/gh-decline.log"
check "a missing dependency stops at implement, for a human" grep -q '"reason":"dependency","stage":"implement"' "$WORK/gh-dependency.log"
check "with the label factory:needs-human" grep -q 'add-label factory:needs-human' "$WORK/gh-dependency.log"
check "an environment report about a download stops for the owner as a dependency" grep -q '"reason":"dependency","stage":"implement"' "$WORK/gh-download.log"
check "never as blocked-env, which goes to repair" bash -c "! grep -q '\"reason\":\"blocked-env\"' '$WORK/gh-download.log'"
check "#112 TC-012 a dependency report still stops as dependency, not as conflict" \
  bash -c "grep -q '\"reason\":\"dependency\",\"stage\":\"implement\"' '$WORK/gh-dependency.log' && ! grep -q '\"reason\":\"conflict\"' '$WORK/gh-dependency.log'"

echo "a requirement that contradicts a project rule (#112)"
# The specifications as the spec and techspec stubs write them (modes conflict*): what the branch must still hold.
E2E_FUNCTIONAL='# Cart

| FR-CART-001 | The shopper adds an item; the cart shows it. |'
E2E_TECHNICAL='# Cart: technical

- TS-CART-005: Store items in memory.
- TS-CART-006: Log with pino.'
declare -A RUN112=()
for mode in conflict conflict-edit conflict-case whatever; do
  echo "$mode" >"$GHLOG.mode"; : >"$GHLOG"
  n=$(fresh_issue); RUN112[$mode]=$n
  if FACTORY_LOG_DIR=$WORK/logs$n FACTORY_SECURITY=0 .factory/core/bin/factory run "$n" >"$WORK/run$n.log" 2>&1; then ok "#112 a $mode report ends the run without error"
  else ko "#112 a $mode report ends the run without error"; tail -20 "$WORK/run$n.log"; fi
  cp "$GHLOG" "$WORK/gh-$mode.log"
  git reset -q --hard; git clean -fdq
done
rm -f "$GHLOG.mode"
G fetch -q origin
n=${RUN112[conflict]}
check "TC-007 a conflict report stops at implement with the reason conflict" grep -q '"reason":"conflict","stage":"implement"' "$WORK/gh-conflict.log"
check "TC-007 labelled factory:needs-input" grep -qE "^gh issue edit $n .*--add-label factory:needs-input" "$WORK/gh-conflict.log"
check "TC-007 no later stage is started" bash -c "! grep -qE 'agent (review|verify|triage|merge)' '$WORK/run$n.log' && ! git log --all --grep='Refs: #$n\$' --format=%s | grep -q 'feat: implement'"
check "TC-007 the technical specification on the branch is unchanged: TS-CART-006 still reads Log with pino." \
  test "$(git show "origin/ai-dev/issue-$n:docs/specifications/cart/technical.md")" = "$E2E_TECHNICAL"
check "TC-007 the functional specification on the branch is unchanged" \
  test "$(git show "origin/ai-dev/issue-$n:docs/specifications/cart/functional.md")" = "$E2E_FUNCTIONAL"
n=${RUN112[conflict-edit]}
check "TC-007 a developer who deleted TS-CART-006 before reporting the conflict leaves it on the branch as it was" \
  test "$(git show "origin/ai-dev/issue-$n:docs/specifications/cart/technical.md")" = "$E2E_TECHNICAL"
check "TC-008 'category: CONFLICT ' (other cases, a trailing space) stops as conflict too" grep -q '"reason":"conflict","stage":"implement"' "$WORK/gh-conflict-case.log"
check "TC-009 the stop comment says a requirement of the change contradicts a project rule" grep -qF 'a requirement of the change contradicts a project rule' "$WORK/gh-conflict.log"
check "TC-009 and that only the owner can change one or the other" grep -qiF 'only the owner can change one or the other' "$WORK/gh-conflict.log"
check "TC-009 and quotes the report in full, its last line included" bash -c "
  grep -qxF 'Category: conflict' '$WORK/gh-conflict.log' && grep -qxF 'TS-CART-006 needs pino' '$WORK/gh-conflict.log' &&
  grep -qxF 'AGENTS.md: No dependencies' '$WORK/gh-conflict.log'"
check "TC-013 an unknown category keeps its earlier stop (blocked-env)" grep -q '"reason":"blocked-env","stage":"implement"' "$WORK/gh-whatever.log"
check "TC-013 not a conflict stop" nope grep -q '"reason":"conflict"' "$WORK/gh-whatever.log"

echo "a developer who deletes a requirement (#112)"
echo reqdel-once >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.dev"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "TC-020 the run ends without error"
else ko "TC-020 the run ends without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode"
check "TC-020 the second attempt's prompt carries the gate's requirement line" bash -c "
  awk 'BEGIN {RS = \"=====\n\"} NR == 2' '$GHLOG.dev' | grep -qxF 'requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md'"
check "TC-020 the stage passes after attempt 2" bash -c "
  [ \"\$(grep -c '^=====\$' '$GHLOG.dev')\" = 2 ] && git log --all --grep='Refs: #$I\$' --format=%s | grep -q 'feat: implement #$I'"
git reset -q --hard; git clean -fdq

echo reqdel-always >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.dev"
I=$(fresh_issue)
if FACTORY_MAX_ATTEMPTS=2 FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "TC-021 the run stops without error"
else ko "TC-021 the run stops without error"; tail -30 "$WORK/run$I.log"; fi
rm -f "$GHLOG.mode"
check "TC-021 exactly 2 attempts of the developer" test "$(grep -c '^=====$' "$GHLOG.dev" 2>/dev/null)" = 2
check "TC-021 then a failed-gate stop at implement, not a conflict" bash -c "
  grep -q '\"reason\":\"gate\",\"stage\":\"implement\"' '$GHLOG' && ! grep -q '\"reason\":\"conflict\"' '$GHLOG'"
check "TC-021 the stop comment names the deleted requirement" grep -qF 'requirement TS-CART-006 was deleted from' "$GHLOG"
git reset -q --hard; git clean -fdq

echo "the owner edits the specifications after a stop at implement (#112)"
# owner_edits_112 <issue>: after the stop, the owner deletes TS-CART-006 and empties TS-CART-005 in a commit of their
# own on the branch, after the TDD red commit; the base branch does not move, so the resumed stage merges nothing.
E2E_OWNER_TECHNICAL='# Cart: technical

- TS-CART-005:'
owner_edits_112() {
  G fetch -q origin
  G switch -q -C "ai-dev/issue-$1" "origin/ai-dev/issue-$1"
  printf '%s\n' "$E2E_OWNER_TECHNICAL" >docs/specifications/cart/technical.md
  G commit -q -am "the owner drops TS-CART-006 and empties TS-CART-005"
  G push -q origin "ai-dev/issue-$1"
  G switch -q main; G branch -q -D "ai-dev/issue-$1"
}
# run_112 <issue> <mode> <name>: one factory run of the issue with that stub mode ("" for none).
run_112() {
  if [ -n "$2" ]; then echo "$2" >"$GHLOG.mode"; else rm -f "$GHLOG.mode"; fi
  : >"$GHLOG"
  if FACTORY_LOG_DIR=$WORK/logs$1$3 FACTORY_SECURITY=0 .factory/core/bin/factory run "$1" >"$WORK/run$1$3.log" 2>&1; then ok "#112 the $3 run of #$1 ends without error"
  else ko "#112 the $3 run of #$1 ends without error"; tail -20 "$WORK/run$1$3.log"; fi
  rm -f "$GHLOG.mode"; git reset -q --hard; git clean -fdq
}
I=$(fresh_issue)
run_112 "$I" conflict first
owner_edits_112 "$I"
run_112 "$I" "" resumed
check "TC-025 the resumed implement stage passes its gate: the owner's removals after the TDD red commit are not reported" \
  bash -c "git log --all --grep='Refs: #$I\$' --format=%s | grep -q 'feat: implement #$I' && ! grep -q '\"reason\":\"gate\"' '$GHLOG'"
check "TC-025 no requirement line reaches the owner" nope grep -qE '^requirement TS-CART-00[56] ' "$GHLOG"
I=$(fresh_issue)
run_112 "$I" conflict-edit5 first
owner_edits_112 "$I"
run_112 "$I" conflict-edit5 resumed
check "TC-007 the resumed run stops again as conflict" grep -q '"reason":"conflict","stage":"implement"' "$GHLOG"
G fetch -q origin
check "TC-007 a conflict stop after the owner's edit puts back the owner's technical specification, not the one of the TDD red commit" \
  test "$(git show "origin/ai-dev/issue-$I:docs/specifications/cart/technical.md")" = "$E2E_OWNER_TECHNICAL"

echo "a test author who needs another issue's change"
echo tests-issue >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.state"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run stops without error"
else ko "the run stops without error"; tail -20 "$WORK/run$I.log"; fi
check "it waits for that issue at the tests stage, not at the gate" grep -q '"reason":"waiting-issue","stage":"tests".*"waiting_on":12' "$GHLOG"
check "and is never sent to repair as a failed gate" bash -c "! grep -q '\"reason\":\"gate\"' '$GHLOG'"
echo CLOSED >"$GHLOG.state"; : >"$GHLOG"
if FACTORY_LOG_DIR=$WORK/logs${I}b FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run${I}b.log" 2>&1; then ok "resumed once the issue is closed, the run goes on"
else ko "resumed once the issue is closed, the run goes on"; tail -20 "$WORK/run${I}b.log"; fi
check "and the tests are written" grep -q "test: failing tests for #$I" <(git log --all --format=%s)
rm -f "$GHLOG.mode" "$GHLOG.state"

echo "a functional specifier who needs another issue's change"
echo spec-issue >"$GHLOG.mode"; : >"$GHLOG"; rm -f "$GHLOG.state"
I=$(fresh_issue)
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "the run stops without error"
else ko "the run stops without error"; tail -20 "$WORK/run$I.log"; fi
check "it waits for that issue at the spec stage" grep -q '"reason":"waiting-issue","stage":"spec".*"waiting_on":13' "$GHLOG"
check "with no functional question for the owner" bash -c "! grep -q '\"reason\":\"questions\"' '$GHLOG'"
echo CLOSED >"$GHLOG.state"; : >"$GHLOG"
if FACTORY_LOG_DIR=$WORK/logs${I}b FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run${I}b.log" 2>&1; then ok "resumed once the issue is closed, the run goes on"
else ko "resumed once the issue is closed, the run goes on"; tail -20 "$WORK/run${I}b.log"; fi
check "and the specification is written" grep -q "docs(spec): functional specification for #$I" <(git log --all --format=%s)
rm -f "$GHLOG.mode" "$GHLOG.state"

echo "a change started by factory 0.1.0 resumes with this version"
# What 0.1.0 left on a work branch after its first review: its state.json fields, a review without axes.
I=$(fresh_issue)
G switch -q -c "ai-dev/issue-$I" main
C=docs/changes/2026-11-27-1200-issue-$I-add-items-to-the-cart; mkdir -p "$C" src
echo "{\"issue\": $I, \"stage\": \"triage\", \"round\": 1, \"series_start\": 0, \"pr\": \"12\"}" >"$C/state.json"
echo '[{"id":"R1-01","file":"src/cart.txt","line":1,"category":"nit","body":"name it better"}]' >"$C/review-r1.json"
printf '| FR-CART-001 | x |\n' >"$C/testcases.md"; echo implemented >src/cart.txt
G add -A; G commit -q -m "state left by 0.1.0"; G push -q origin "ai-dev/issue-$I"; G switch -q main; G branch -q -D "ai-dev/issue-$I"
: >"$GHLOG"
if FACTORY_LOG_DIR=$WORK/logs$I FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" >"$WORK/run$I.log" 2>&1; then ok "it runs to the end"
else ko "it runs to the end"; tail -20 "$WORK/run$I.log"; fi
check "triage and merge go on from the recorded stage" grep -q '^gh pr merge 12' "$GHLOG"

echo "doctor"
G switch -q main
rc=0; doctor=$(.factory/core/bin/factory doctor 2>&1) || rc=$?
check "doctor passes on a healthy repository" test "$rc" = 0
check "it lists the project's skills and the factory's" grep -q 'factory skill .agents/skills/factory-request/SKILL.md' <<<"$doctor"
check "it sees no credential in .git/config" grep -q 'ok    .git/config holds no credential' <<<"$doctor"
git config --local http.https://github.com/.extraheader "AUTHORIZATION: basic dG9rZW4="
rc=0; doctor=$(.factory/core/bin/factory doctor 2>&1) || rc=$?
check "a token left in .git/config is an error" bash -c "[ $rc = 1 ] && grep -q 'ERROR .git/config holds a credential' <<<'$doctor'"
git config --local --unset http.https://github.com/.extraheader

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
