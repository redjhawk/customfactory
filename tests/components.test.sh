#!/usr/bin/env bash
# Monorepos: components declared in config.sh (FACTORY_COMPONENTS). Offline, with stub `gh` and `claude`, like e2e.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); [ -n "${KEEP:-}" ] || trap 'pkill -f "^sleep 6[0]$" 2>/dev/null || true; rm -rf "$WORK"' EXIT
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export FACTORY_CHECKS_GRACE=0 FACTORY_CHECKS_POLL=0
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# ---- stubs ----
BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; export GHLOG
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHLOG"
issue=$(cat "$GHLOG.issue")
# The issue is a component's sub-issue when the test gave its body; otherwise it is the parent change.
body() { if [ -e "$GHLOG.subbody" ]; then cat "$GHLOG.subbody"; else echo "Locate the phone on the map."; fi; }
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "issue view")
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      jq -cn --argjson n "$issue" --arg b "$(body)" '{number: $n, title: "Locate the phone", body: $b, author: {login: "owner"}, comments: []}'
    elif [[ " $* " == *" body,author "* ]]; then jq -cn --arg b "$(body)" '{body: $b, author: {login: "owner"}}'
    elif [[ " $* " == *" title "* ]]; then echo "Locate the phone"
    elif [[ " $* " == *" state "* ]]; then echo OPEN; fi ;;
  "issue comment") cat >>"$GHLOG" ;;
  "issue create") # the next of the fresh issues the test listed in $GHLOG.created, one per line
    n=$(head -1 "$GHLOG.created"); sed -i 1d "$GHLOG.created"
    while [ $# -gt 0 ]; do [ "$1" = --body ] && printf '%s\n' "$2" >"$GHLOG.body$n"; shift; done
    echo "https://github.com/owner/repo/issues/$n" ;;
  "pr list") ;;
  "pr create") echo "https://github.com/owner/repo/pull/12" ;;
  "pr view") if [ -e "$GHLOG.merged" ]; then echo MERGED; else echo OPEN; fi ;;
  "pr checks") echo '[]' ;;
  "pr merge") touch "$GHLOG.merged" ;;
  "api repos/owner/repo/issues/$(cat "$GHLOG.parent" 2>/dev/null)/sub_issues?per_page=100") cat "$GHLOG.siblings" 2>/dev/null || echo '[]' ;;
  "api repos/{owner}/{repo}/issues/"*) case $2 in */parent|*/sub_issues) ;; *) echo 900 ;; esac ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
prompt=$2
printf '%s\n' "$*" | tr '\n' ' ' >>"$GHLOG.claude"; echo >>"$GHLOG.claude"
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
out=$(sed -n 's/^- Write your \(findings\|decisions\|report\|summary\) to \(.*\)$/\2/p' <<<"$prompt" | head -1)
root=$(sed -n 's/^- Component: `[^`]*` (root `\([^`]*\)`).*/\1/p' <<<"$prompt" | head -1)
mode=$(cat "$GHLOG.mode" 2>/dev/null)
case "$prompt" in
  *"## Functional specifier"*)
    mkdir -p docs/specifications/locate
    printf '# Locate\n\n| FR-LOC-001 | The owner sees the phone on the map. |\n' >docs/specifications/locate/functional.md
    case "$prompt" in *"verify stage is enabled"*) printf '1. Open the map → the phone is on it\n' >"$change/feature-path.md" ;; esac ;;
  *"## Use-case writer"*) mkdir -p docs/use-cases/locate; echo "UC-LOC-001 covers FR-LOC-001" >docs/use-cases/locate/UC-LOC-001.md ;;
  *"## Test designer"*)
    printf '| TC-001 | FR-LOC-001 | unit | Given a position, When asked, Then it is shown |\n' >"$change/testcases.md"
    case "$prompt" in *"contract tests derived"*) printf '| TC-002 | contract | example GET /position → 200 {"lat":1} |\n' >>"$change/testcases.md" ;; esac ;;
  *"## Technical specifier"*)
    case $mode in
      single) echo "Change server/src/position.txt." >docs/specifications/locate/technical.md ;;
      split|split-open|gap)
        echo "Change server/src/position.txt and app/src/position.txt." >docs/specifications/locate/technical.md
        if [ "$mode" = split-open ]; then printf '# Contract\n\nGET /position: fields TBD\n' >docs/specifications/locate/contract.md
        elif [ ! -e "$GHLOG.nocontract" ]; then printf '# Contract\n\nGET /position → 200 {"lat": number}\n' >docs/specifications/locate/contract.md; fi ;;
    esac ;;
  *"## Test author"*)
    ids=$(grep -oE 'TC-[0-9]{3}' "$change/testcases.md" | sort -u | tr '\n' ' ')
    printf '# %s\ngrep -q implemented %ssrc/position.txt\n' "$ids" "$root" >"${root}position.test.sh" ;;
  *"## Developer"*)
    if [ "$mode" = gap ]; then printf 'Category: contract\nThe contract has no error for an unknown phone.\n' >"$change/blocked.md"; echo '{"result":"blocked"}'; exit 0; fi
    mkdir -p "${root}src"; echo implemented >"${root}src/position.txt"
    [ "$mode" != sneaky ] || echo "changed on one side" >>docs/specifications/locate/contract.md ;;
  *"## Live-system verifier"*) echo '{"steps":[{"step":"Open the map","status":"pass","observed":"shown"}],"findings":[]}' >"$out" ;;
  *"spec axis"*|*"standards axis"*) echo '[]' >"$out" ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

# ---- repository: a server and an app ----
git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/server/src" "$R/app/src"; cd "$R"
G init -q -b main; echo s >server/src/base.txt; echo a >app/src/base.txt
G add -A; G commit -q -m init; G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_COMPONENTS=("server=server/" "app=app")
suite() { local t; echo "$1" >>"$GHLOG.suites"; for t in "$1"/*.test.sh; do [ -e "$t" ] || continue; bash "$t" || return 1; done; }
component_server() {
  FACTORY_STACK="Rust server"; FACTORY_TEST_HINT="cargo test"; FACTORY_TEST_FILE_PATTERN='^server/.*\.test\.sh$'
  project_tests() { suite server; }
}
component_app() {
  FACTORY_STACK="Kotlin app"; FACTORY_TEST_HINT="gradle test"; FACTORY_TEST_FILE_PATTERN='^app/.*\.test\.sh$'
  FACTORY_REQUIRED_TOOLS=(bash)
  project_tests() { suite app; }
  project_start() { sleep 60; }
}
EOF
G add -A; G commit -q -m factory; G push -q origin main
BASE=$(git rev-parse HEAD)

reset() { # reset <mode> <issue>: a fresh origin state and logs, the fake GitHub showing <issue> as a parent change
  cd "$R"; git checkout -q -f main; git reset -q --hard "$BASE"; git clean -qfdx -e .factory
  G push -q -f origin main
  # shellcheck disable=SC2046
  git push -q origin --delete $(git ls-remote --heads origin 'ai-dev/*' | sed 's#.*refs/heads/##') 2>/dev/null || true
  git fetch -q --prune origin
  rm -f "$GHLOG"*; : >"$GHLOG"; echo "$1" >"$GHLOG.mode"; echo "$2" >"$GHLOG.issue"; echo "$2" >"$GHLOG.parent"
}
run_issue() { FACTORY_LOG_DIR=$WORK/logs FACTORY_SECURITY=0 .factory/core/bin/factory run "$1" >"$WORK/run.log" 2>&1; }
state() { local c; git fetch -q origin; c=$(git log --all -1 --format=%H -- "docs/changes/*issue-$1-*/state.json"); git show "$c:$(git ls-tree -r --name-only "$c" | grep -m1 "issue-$1-.*/state.json")"; }
export -f state

echo "a flat config.sh is unaffected (gates.test.sh and e2e.test.sh cover it); with components:"
check "the config loads" bash -c "cd '$R' && source .factory/core/bin/lib.sh && FACTORY_BIN=.factory/core/bin load_config && [ -z \"\$COMPONENT\" ] && ! declare -F project_tests"
check "a component's settings apply once it is active" bash -c "cd '$R' && source .factory/core/bin/lib.sh && FACTORY_BIN=.factory/core/bin load_config && activate_component app && [ \"\$FACTORY_STACK\" = 'Kotlin app' ] && [ \"\${FACTORY_CODE_PATHS[*]}\" = 'app/**' ] && declare -F project_start"
check "and the other's do not leak" bash -c "cd '$R' && source .factory/core/bin/lib.sh && FACTORY_BIN=.factory/core/bin load_config && activate_component app && activate_component server && [ \"\$FACTORY_STACK\" = 'Rust server' ] && ! declare -F project_start && [ \${#FACTORY_REQUIRED_TOOLS[@]} = 0 ]"
check "a component without its function is an error" bash -c "cd '$R' && source .factory/core/bin/lib.sh && FACTORY_BIN=.factory/core/bin && FACTORY_HOME=\$PWD/.factory && FACTORY_COMPONENTS=(x=x/) && ! check_components"
check "skipping techspec is refused" bash -c "cd '$R' && echo 'FACTORY_SKIP_STAGES=techspec' >>.factory/config.sh && source .factory/core/bin/lib.sh && FACTORY_BIN=.factory/core/bin; ! (load_config) 2>/dev/null; git checkout -q .factory/config.sh"

echo "a change confined to one component"
ISSUE_SINGLE=$(fresh_issue)
reset single "$ISSUE_SINGLE"
if run_issue "$ISSUE_SINGLE"; then ok "the run ends without error"; else ko "the run ends without error"; tail -30 "$WORK/run.log"; fi
check "it is bound to server" bash -c "state $ISSUE_SINGLE | jq -e '.components == [\"server\"] and .stage == \"done\"'"
check "no split" bash -c "! grep -q 'specification and contract' '$GHLOG'"
check "only the server suite ran" bash -c "grep -qx server '$GHLOG.suites' && ! grep -qx app '$GHLOG.suites'"
check "the developer may edit server/ only" bash -c "grep -- '## Developer' '$GHLOG.claude' | grep -q 'Edit(server/\*\*)' && ! grep -- '## Developer' '$GHLOG.claude' | grep -q 'Edit(app/'"
check "the developer sees the server stack only" bash -c "grep -- '## Developer' '$GHLOG.claude' | grep -q 'Stack: Rust server' && ! grep -- '## Developer' '$GHLOG.claude' | grep -q 'Kotlin app'"
check "the spec stage saw every component" bash -c "grep -- '## Functional specifier' '$GHLOG.claude' | grep -q 'Kotlin app'"
check "the server tests were locked" bash -c "git log --all -p | grep -q '^+.*server/position.test.sh'"
check "no verify stage, with a log line" grep -q 'component server has no project_start; no live verify stage' "$WORK/run.log"

echo "a change across components without a contract"
ISSUE_NOCONTRACT=$(fresh_issue)
reset split "$ISSUE_NOCONTRACT"; touch "$GHLOG.nocontract"
run_issue "$ISSUE_NOCONTRACT" || true
check "the techspec gate asks for a contract" grep -q 'writes no contract' "$GHLOG"

echo "a contract with open points"
ISSUE_OPEN=$(fresh_issue)
reset split-open "$ISSUE_OPEN"
run_issue "$ISSUE_OPEN" || true
check "the techspec gate rejects it" grep -q 'the contract has open points' "$GHLOG"

echo "a change across components with a complete contract"
ISSUE_SPLIT=$(fresh_issue)
# The sub-issues the factory opens get fresh issues too, in this order: the server's, the app's, and one that must stay unused.
SUB_SERVER=$(fresh_issue) SUB_APP=$(fresh_issue) SUB_EXTRA=$(fresh_issue)
reset split "$ISSUE_SPLIT"; printf '%s\n' "$SUB_SERVER" "$SUB_APP" "$SUB_EXTRA" >"$GHLOG.created"
if run_issue "$ISSUE_SPLIT"; then ok "the run ends without error"; else ko "the run ends without error"; tail -30 "$WORK/run.log"; fi
check "the specification and contract PR is merged" bash -c "grep -q 'pr create .*specification and contract' '$GHLOG' && [ -e '$GHLOG.merged' ]"
check "one sub-issue per component" bash -c "[ -s '$GHLOG.body$SUB_SERVER' ] && [ -s '$GHLOG.body$SUB_APP' ] && [ ! -e '$GHLOG.body$SUB_EXTRA' ]"
check "each one names its component and the contract" bash -c "grep -q '\"component\":\"server\"' '$GHLOG.body$SUB_SERVER' && grep -q '\"component\":\"app\"' '$GHLOG.body$SUB_APP' && grep -q 'contract.md' '$GHLOG.body$SUB_SERVER'"
check "and waits, unblocked and unlabelled, for the supervisor's queue or a dispatch" bash -c "! grep -qE 'issue edit ($SUB_SERVER|$SUB_APP) .*--add-label' '$GHLOG' && ! grep -qi 'blocked by' '$GHLOG.body$SUB_SERVER'"
check "no code was written" bash -c "! grep -q 'Developer' '$GHLOG.claude'"
check "the parent is left for its components" bash -c "state $ISSUE_SPLIT | jq -e '.stage == \"done\" and .subs.server == $SUB_SERVER'"
cp "$GHLOG.body$SUB_SERVER" "$WORK/sub-server.md"; cp "$GHLOG.body$SUB_APP" "$WORK/sub-app.md"
SPLIT_BASE=$(git ls-remote origin main | cut -f1)

echo "a component's sub-issue"
git fetch -q origin; git checkout -q -f main; git reset -q --hard origin/main
rm -f "$GHLOG"*; : >"$GHLOG"; echo sneaky >"$GHLOG.mode"; echo "$SUB_SERVER" >"$GHLOG.issue"; cp "$WORK/sub-server.md" "$GHLOG.subbody"
echo "$ISSUE_SPLIT" >"$GHLOG.parent"
echo "[{\"number\":$SUB_SERVER,\"state\":\"open\"},{\"number\":$SUB_APP,\"state\":\"closed\"}]" >"$GHLOG.siblings"
if run_issue "$SUB_SERVER"; then ok "the run ends without error"; else ko "the run ends without error"; tail -30 "$WORK/run.log"; fi
check "it starts at the test cases" bash -c "! grep -q 'Functional specifier\|Technical specifier' '$GHLOG.claude'"
check "with contract tests" bash -c "git log --all -p | grep -q '^+| TC-002 | contract'"
check "only the server suite ran" bash -c "grep -qx server '$GHLOG.suites' && ! grep -qx app '$GHLOG.suites'"
check "the contract is read-only for it" bash -c "grep -- '## Developer' '$GHLOG.claude' | grep -q 'disallowedTools .*Edit(docs/specifications/locate/contract.md)'"
check "and its edit was put back" bash -c "[ \"\$(git show origin/main:docs/specifications/locate/contract.md)\" = \"\$(git show $SPLIT_BASE:docs/specifications/locate/contract.md)\" ]"
check "the last component merged closes the parent" grep -qE "^gh issue close $ISSUE_SPLIT( |$)" "$GHLOG"

echo "a component that finds a gap in the contract"
git checkout -q -f main; git reset -q --hard origin/main
git push -q origin --delete "ai-dev/issue-$SUB_APP" 2>/dev/null || true
rm -f "$GHLOG"*; : >"$GHLOG"; echo gap >"$GHLOG.mode"; echo "$SUB_APP" >"$GHLOG.issue"; cp "$WORK/sub-app.md" "$GHLOG.subbody"
echo "$ISSUE_SPLIT" >"$GHLOG.parent"
run_issue "$SUB_APP" || true
check "the run stops as contract" grep -q '"reason":"contract"' "$GHLOG"
check "and reports it on the parent" grep -qE "^gh issue comment $ISSUE_SPLIT( |$)" "$GHLOG"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
