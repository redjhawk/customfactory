#!/usr/bin/env bash
# Repair within the issue's component, one-way fixes left to the owner (#213). Offline: the real repair.sh in
# throw-away repositories with a bare origin each, stub `gh` and `claude` only (they record what they are given).
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'chmod -R u+w "$WORK" 2>/dev/null || true; rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '       got: %s\n' "$2"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "$2"; fi; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
nope() { ! "$@"; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
# The configuration comes from the throw-away repositories only, never from the environment of the runner.
unset -v FACTORY_HOME FACTORY_SENSITIVE_EXCEPT FACTORY_COMPONENTS FACTORY_REPAIR_ATTEMPTS FACTORY_LOG_NOISE GITHUB_RUN_ID FACTORY_TRUSTED_ACTORS
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com
export LC_ALL=C

# ---- stubs: the system boundaries ----
STUBS=$WORK/stubs; mkdir -p "$STUBS"
cat >"$STUBS/gh" <<'EOF'
#!/usr/bin/env bash
# Records every call in $SCN/gh.log, issue comments in $SCN/comment.<n>, the pull request body in $SCN/pr-body.
printf '%s\n' "$*" >>"$SCN/gh.log"
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "api --paginate")
    jq -cn --arg r "$STOP_REASON" --arg p "$STOP_PROGRESS" \
      '[{user: {login: "owner"}, body: ("<!-- factory-supervisor " + ({action: "repair", reason: $r, progress: $p, attempt: 1} | tojson) + " -->\nRepair.")}]' ;;
  "issue view")
    case "$*" in
      *labels*) echo factory:implement ;;
      *) jq -cn --argjson n "$3" '{number: $n, title: "t", body: "b", author: {login: "owner"}, comments: []}' ;;
    esac ;;
  "run list") echo '[]' ;;
  "pr create")
    while [ $# -gt 0 ]; do
      case $1 in
        --body) printf '%s' "$2" >"$SCN/pr-body" ;;
        --body-file) if [ "$2" = - ]; then cat >"$SCN/pr-body"; else cp "$2" "$SCN/pr-body"; fi ;;
      esac
      shift
    done
    echo https://github.com/owner/repo/pull/50 ;;
  "issue comment") n=$(($(find "$SCN" -maxdepth 1 -name 'comment.*' | wc -l) + 1)); cat >"$SCN/comment.$n" ;;
esac
exit 0
EOF
cat >"$STUBS/claude" <<'EOF'
#!/usr/bin/env bash
# Records the prompt and the allowed tools of each attempt, then applies $SCN/fix.sh and writes $SCN/summary.
n=$(($(find "$SCN" -maxdepth 1 -name 'prompt.*' | wc -l) + 1))
while [ $# -gt 0 ]; do
  case $1 in
    -p) printf '%s' "$2" >"$SCN/prompt.$n"; shift ;;
    --allowedTools) printf '%s' "$2" >"$SCN/tools.$n"; shift ;;
  esac
  shift
done
mkdir -p .factory-repair
[ ! -f "$SCN/fix.sh" ] || bash "$SCN/fix.sh"
if [ -f "$SCN/summary" ]; then cp "$SCN/summary" .factory-repair/summary.md; else echo "Result: fixed" >.factory-repair/summary.md; fi
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$STUBS/gh" "$STUBS/claude"

# ---- fixtures ----
# The monorepo: components server and agent, one-way paths ^agent/ and pattern token. Each suite prints its name,
# appends it to $SCN/suites and fails when $SCN/<name>-fails exists. Variants through the environment of the run:
# CFG_REVERSED (declaration order agent, server) and CFG_SERVER_SRC (server also declares src/**).
MONO=$WORK/mono; mkdir -p "$MONO"; cd "$MONO"
G init -q -b main
mkdir -p server/src server/tests agent/src agent/tests src docs
echo 'fn lib() {}' >server/src/lib.rs
printf 'fn auth() {}\n// token check\n' >server/src/auth.rs
echo 'fn x() {}' >server/tests/x.rs
printf '#!/usr/bin/env bash\necho agent tests\n' >agent/tests/run.sh
echo a >agent/src/a.txt
echo base >src/base.txt
echo '# Docs' >docs/README.md
G add -A; G commit -q -m init
"$ROOT/install.sh" --from "$ROOT" --target "$MONO" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
if [ -n "${CFG_REVERSED:-}" ]; then FACTORY_COMPONENTS=("agent=agent/" "server=server/"); else FACTORY_COMPONENTS=("server=server/" "agent=agent/"); fi
FACTORY_SENSITIVE_PATTERN='(^|/)\.(env|npmrc)$'
FACTORY_SENSITIVE_EXCEPT=
FACTORY_ONE_WAY_PATHS='^agent/'
FACTORY_ONE_WAY_PATTERN='token'
fixture_suite() { echo "SUITE-${1^^}-RAN"; echo "$1" >>"$SCN/suites"; [ ! -e "$SCN/$1-fails" ]; }
component_server() {
  FACTORY_STACK="Rust server (stack literal S1)"
  FACTORY_TEST_HINT="cargo test in server (hint literal S2)"
  FACTORY_CODE_PATHS=("server/**")
  [ -z "${CFG_SERVER_SRC:-}" ] || FACTORY_CODE_PATHS+=("src/**")
  FACTORY_CODE_COMMANDS=("Bash(server-suite:*)")
  FACTORY_TEST_FILE_PATTERN='(^|/)tests/'
  project_tests() { fixture_suite server; }
}
component_agent() {
  FACTORY_STACK="Shell agent (stack literal A1)"
  FACTORY_TEST_HINT="bash agent/tests/run.sh (hint literal A2)"
  FACTORY_CODE_PATHS=("agent/**")
  FACTORY_CODE_COMMANDS=("Bash(agent-suite:*)")
  FACTORY_TEST_FILE_PATTERN='(^|/)tests/'
  project_tests() { fixture_suite agent; }
}
EOF
G add -A; G commit -q -m factory
# work_branch <issue> <state.json> [component root]...: the issue's work branch, its state and technical specification.
work_branch() {
  local issue=$1 state=$2 d r; shift 2
  G switch -q -c "ai-dev/issue-$issue" main
  d="docs/changes/2026-12-01-0000-issue-$issue-x"; mkdir -p "$d" docs/specifications/x
  printf '%s\n' "$state" >"$d/state.json"
  { echo "# Technical specification"; for r in "$@"; do echo "- \`${r}src/x\`"; done; } >docs/specifications/x/technical.md
  G add -A; G commit -q -m "work of #$issue"; G switch -q main
}
work_branch 7 '{"stage":"implement","round":1,"components":["server"]}' server/
work_branch 8 '{"stage":"implement","round":1,"components":["agent"]}' agent/
work_branch 9 '{"stage":"spec","round":0}'
work_branch 11 '{"stage":"implement","round":1,"components":["server","agent"]}' server/ agent/
work_branch 12 '{"stage":"implement","round":1,"components":["web"]}' web/
# Issue 10 has no work branch.

# A flat configuration (no FACTORY_COMPONENTS).
FLAT=$WORK/flat; mkdir -p "$FLAT/src"; cd "$FLAT"
G init -q -b main; echo base >src/base.txt; G add -A; G commit -q -m init
"$ROOT/install.sh" --from "$ROOT" --target "$FLAT" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_PATHS=("src/**" "tests/**")
FACTORY_SENSITIVE_PATTERN='(^|/)\.(env|npmrc)$'
FACTORY_SENSITIVE_EXCEPT=
project_tests() { echo SUITE-FLAT-RAN; echo flat >>"$SCN/suites"; }
EOF
G add -A; G commit -q -m factory
cd "$WORK"

# scn <name>: a new scenario folder (what the stubs record, the origin and the clone of this run).
scn() { SCN=$WORK/scn/$1; mkdir -p "$SCN"; rm -f "$SCN/fix.sh"; }
fix() { cat >"$SCN/fix.sh"; }
# repair <issue> [VAR=value]...: repair.sh in a fresh clone of a fresh origin (TEMPLATE, the monorepo by default).
repair() {
  local issue=$1 rc=0; shift
  git clone -q --bare "${TEMPLATE:-$MONO}" "$SCN/origin.git"
  git clone -q -b main "$SCN/origin.git" "$SCN/repo"
  (cd "$SCN/repo" && env PATH="$STUBS:$PATH" SCN="$SCN" FACTORY_TRUSTED_ACTORS=owner FACTORY_LOG_DIR="$SCN/logs" \
    STOP_REASON="${STOP_REASON:-gate}" STOP_PROGRESS="${STOP_PROGRESS:-implement/1}" "$@" \
    .factory/core/bin/repair.sh "$issue") >"$SCN/out.log" 2>&1 || rc=$?
  echo "$rc" >"$SCN/rc"
}
# What the stubs recorded.
edits() { tr ',' '\n' 2>/dev/null <"$SCN/tools.1" | grep '^Edit(' | sort | tr '\n' ' ' || true; }
cmds() {
  tr ',' '\n' 2>/dev/null <"$SCN/tools.1" | grep '^Bash(' |
    grep -vxE 'Bash\((bash -n|git diff|git status|git log|git show|date -u):\*\)' | sort | tr '\n' ' ' || true
}
merged() { grep -q '^pr merge' "$SCN/gh.log" 2>/dev/null; }
pr_opened() { grep -q '^pr create' "$SCN/gh.log" 2>/dev/null; }
comments() { cat "$SCN"/comment.* 2>/dev/null || true; }
ncomments() { find "$SCN" -maxdepth 1 -name 'comment.*' | wc -l | tr -d ' '; }
suites() { tr '\n' ' ' 2>/dev/null <"$SCN/suites" || true; }
prompt() { cat "$SCN/prompt.$1" 2>/dev/null || true; }
has() { grep -qE -- "$2" <<<"$1"; }
hasF() { grep -qF -- "$2" <<<"$1"; }
SHARED="Edit(.factory-repair/**) Edit(.factory/local/**) Edit(docs/**) "
show_log() { [ "$FAILS" = "$1" ] || tail -15 "$SCN/out.log"; }

echo "the repair works in the issue's component"
scn tc001-server
fix <<<'echo "fn x() { fixed }" >server/tests/x.rs'
repair 7
f=$FAILS
eq "TC-001 a server issue's repair may edit server's code paths and the shared paths" "$(edits)" "${SHARED}Edit(server/**) "
eq "TC-001 and may run server's commands" "$(cmds)" "Bash(server-suite:*) "
check "TC-001 the prompt gives server's stack" hasF "$(prompt 1)" "Rust server (stack literal S1)"
check "TC-001 the prompt gives server's test hint" hasF "$(prompt 1)" "cargo test in server (hint literal S2)"
# TC-002 on the same run.
check "TC-002 a server issue's repair may edit no agent/ path" nope has "$(edits)" 'agent/'
check "TC-002 and may run no agent command" nope hasF "$(cmds)" "agent-suite"
check "TC-002 and is not given the default src/** nor tests/**" nope has "$(edits)" 'Edit\((src|tests)/\*\*\)'
show_log "$f"

scn tc001-agent
fix <<<'echo "echo fixed" >agent/tests/run.sh'
repair 8
eq "TC-001 an agent issue's repair may edit agent's code paths and the shared paths, not server's" "$(edits)" "Edit(.factory-repair/**) Edit(.factory/local/**) Edit(agent/**) Edit(docs/**) "
eq "TC-001 and may run agent's commands, not server's" "$(cmds)" "Bash(agent-suite:*) "
check "TC-001 the prompt gives agent's stack" hasF "$(prompt 1)" "Shell agent (stack literal A1)"
check "TC-001 the prompt gives agent's test hint" hasF "$(prompt 1)" "bash agent/tests/run.sh (hint literal A2)"
check "TC-001 the prompt does not give server's stack" nope hasF "$(prompt 1)" "Rust server (stack literal S1)"
check "TC-001 the prompt does not give server's test hint" nope hasF "$(prompt 1)" "cargo test in server (hint literal S2)"

scn tc002-src
fix <<<'echo "fn x() { fixed }" >server/tests/x.rs'
repair 7 CFG_SERVER_SRC=1
eq "TC-002 src/** is allowed when the server component itself declares it" "$(edits)" "${SHARED}Edit(server/**) Edit(src/**) "

echo "the check runs the issue's component's suite"
scn tc003
fix <<<'echo "fn x() { fixed }" >server/tests/x.rs'
: >"$SCN/agent-fails"
repair 7
f=$FAILS
eq "TC-003 only server's suite runs for a server issue" "$(suites)" "server "
check "TC-003 the fix is merged although the agent suite would fail" merged
# TC-013 on the same run: an ordinary fix is merged and the issue relaunched, as today.
check "TC-013 the pull request is merged with --merge" grep -qE '^pr merge 50 .*--merge' "$SCN/gh.log"
check "TC-013 the issue gets the relaunch comment of a repaired stop" hasF "$(comments)" '"action":"relaunch","reason":"repaired"'
show_log "$f"

scn tc003-fails
fix <<<'echo "fn x() { fixed }" >server/tests/x.rs'
: >"$SCN/server-fails"
repair 7
check "TC-003 a fix failing server's suite is not merged" nope merged
check "TC-003 the next attempt is given the failure" hasF "$(prompt 2)" "SUITE-SERVER-RAN"
check "TC-003 after the last attempt the give-up comment is posted" hasF "$(comments)" '"action":"give-up"'

echo "an issue without a component is repaired in the shared paths"
for v in "9 spec-no-component" "10 no-work-branch" "11 two-components" "12 undeclared-component"; do
  scn "tc004-${v#* }"
  echo "Result: cannot-fix" >"$SCN/summary"
  STOP_PROGRESS=spec/0 repair "${v%% *}"
  eq "TC-004 ${v#* }: the repair may edit only the shared paths" "$(edits)" "$SHARED"
  eq "TC-004 ${v#* }: and may run no component command" "$(cmds)" ""
done

scn tc005
printf 'Result: cannot-fix\nthe fix is in component code: server/src/lib.rs\n' >"$SCN/summary"
STOP_REASON=blocked-env STOP_PROGRESS=spec/0 repair 9
line=$(grep -m1 'none is bound to this issue' "$SCN/prompt.1" 2>/dev/null || true)
check "TC-005 the prompt says that no component is bound to the issue" test -n "$line"
check "TC-005 and lists .factory/local/ among the editable paths" hasF "$line" ".factory/local/"
check "TC-005 and lists the documentation root among the editable paths" hasF "$line" "docs/"
check "TC-005 the give-up comment carries the summary line" hasF "$(comments)" "the fix is in component code: server/src/lib.rs"
check "TC-005 the comment is a give-up" hasF "$(comments)" '"action":"give-up"'
check "TC-005 nothing is merged" nope merged

scn tc005-no-files
printf 'Result: cannot-fix\nthe fix is in component code.\n' >"$SCN/summary"
STOP_REASON=blocked-env STOP_PROGRESS=spec/0 repair 9
check "TC-005 without file names the comment still says the fix is in component code" hasF "$(comments)" "the fix is in component code"
check "TC-005 and no pull request is merged" nope merged

echo "without a component every suite runs, in declaration order"
scn tc006
fix <<<'mkdir -p .factory/local; echo note >.factory/local/note.md'
STOP_PROGRESS=spec/0 repair 9
f=$FAILS
eq "TC-006 server's suite runs, then agent's" "$(suites)" "server agent "
check "TC-006 the fix is merged" merged
check "TC-013 a .factory/local/ fix of an issue without component is merged and relaunched" hasF "$(comments)" '"action":"relaunch","reason":"repaired"'
show_log "$f"

scn tc006-agent-fails
fix <<<'mkdir -p .factory/local; echo note >.factory/local/note.md'
: >"$SCN/agent-fails"
STOP_PROGRESS=spec/0 repair 9
check "TC-006 a failing agent suite: not merged" nope merged
check "TC-006 and the check names agent as the failing suite" hasF "$(prompt 2)" "the suite of component agent fails"

scn tc006-server-fails
fix <<<'mkdir -p .factory/local; echo note >.factory/local/note.md'
: >"$SCN/server-fails"
STOP_PROGRESS=spec/0 repair 9
check "TC-006 a failing first suite: not merged" nope merged
check "TC-006 and the check names server as the failing suite" hasF "$(prompt 2)" "the suite of component server fails"

scn tc006-reversed
fix <<<'mkdir -p .factory/local; echo note >.factory/local/note.md'
STOP_PROGRESS=spec/0 repair 9 CFG_REVERSED=1
eq "TC-006 with the declaration order reversed, agent's suite runs first" "$(suites)" "agent server "

echo "a flat configuration is repaired as before"
scn tc007
fix <<<'echo fixed >src/fix.txt'
TEMPLATE=$FLAT repair 5
f=$FAILS
eq "TC-007 the flat permissions: src/**, tests/** and the shared paths" "$(edits)" "${SHARED}Edit(src/**) Edit(tests/**) "
eq "TC-007 and no command" "$(cmds)" ""
eq "TC-007 the single suite runs once" "$(suites)" "flat "
check "TC-007 the fix is merged" merged
show_log "$f"

echo "a one-way fix waits for the owner"
scn tc008
fix <<<'printf "#!/usr/bin/env bash\necho fixed\n" >agent/tests/run.sh'
STOP_REASON=blocked-env STOP_PROGRESS=implement/1 repair 8
f=$FAILS
check "TC-008 the fix branch is pushed to origin" test -n "$(git --git-dir="$SCN/origin.git" for-each-ref --format='%(refname)' 'refs/heads/factory-repair/issue-8-*')"
check "TC-008 its pull request is opened" pr_opened
check "TC-008 and never merged" nope merged
check "TC-008 no relaunch comment is posted" nope hasF "$(comments)" '"action":"relaunch"'
body=$(cat "$SCN/pr-body" 2>/dev/null || true)
check "TC-009 the body lists agent/tests/run.sh by path" has "$body" 'agent/tests/run\.sh.*by path'
check "TC-009 the body says a human merges it" has "$body" '[Hh]uman'
check "TC-009 the body never says the factory merged it" nope has "$body" '[Mm]erged by the factory'
eq "TC-011 exactly one comment is posted on the issue" "$(ncomments)" 1
c=$(comments)
check "TC-011 the comment links the pull request" hasF "$c" "https://github.com/owner/repo/pull/50"
check "TC-011 the comment lists agent/tests/run.sh" hasF "$c" "agent/tests/run.sh"
check "TC-011 the comment says merging it resumes the issue at stage implement" has "$c" '[Mm]erg[^.]*resume[^.]*implement'
check "TC-011 the comment carries no relaunch marker" nope hasF "$c" '"action":"relaunch"'
check "TC-011 the issue is labelled factory:needs-human" grep -qxF 'issue edit 8 --add-label factory:needs-human' "$SCN/gh.log"
check "TC-011 the earlier stage label is removed" grep -qxF 'issue edit 8 --remove-label factory:implement' "$SCN/gh.log"
eq "TC-011 the repair run exits 0" "$(cat "$SCN/rc")" 0
show_log "$f"

# TC-020 on the same run: the supervisor relaunches once after the owner merges the pull request.
eq "TC-020 the agent issue's repair had agent's permissions" "$(edits) $(cmds)" "Edit(.factory-repair/**) Edit(.factory/local/**) Edit(agent/**) Edit(docs/**)  Bash(agent-suite:*) "
check "TC-020 the pull request was opened and not merged" test -n "$(pr_opened && ! merged && echo y)"
check "TC-020 the issue is labelled factory:needs-human" grep -qxF 'issue edit 8 --add-label factory:needs-human' "$SCN/gh.log"
cat >"$WORK/e2e.mjs" <<'EOF'
import { existsSync, readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
const { decide, FACTORY_MARKER } = await import(pathToFileURL(process.env.SUPERVISOR).href);
const NOW = '2026-12-24T12:00:00Z';
const ago = (m) => new Date(Date.parse(NOW) - m * 60_000).toISOString();
const oneWay = process.env.ONE_WAY && existsSync(process.env.ONE_WAY) ? readFileSync(process.env.ONE_WAY, 'utf8') : '';
const comments = [
  { author: 'owner', createdAt: ago(290), body: `${FACTORY_MARKER}\n<!-- factory-stop ${JSON.stringify({ reason: 'blocked-env', stage: 'implement', round: 1 })} -->\nStopped.` },
  { author: 'owner', createdAt: ago(200), body: `${FACTORY_MARKER}\n<!-- factory-supervisor ${JSON.stringify({ action: 'repair', reason: 'blocked-env', progress: 'implement/1', attempt: 1 })} -->\nRepair.` },
  ...(oneWay ? [{ author: 'owner', createdAt: ago(100), body: oneWay }] : []),
];
const snap = (cs) => ({ now: NOW, labels: ['ai-dev', 'factory:needs-human'], comments: cs, runsSince: null, trusted: ['owner'], blockers: {},
  runs: [{ createdAt: ago(300), updatedAt: ago(299), status: 'completed', conclusion: 'failure' }], pulls: { 50: 'MERGED' } });
const first = decide(snap(comments));
const relaunch = `<!-- factory-supervisor ${JSON.stringify({ action: 'relaunch', reason: first.reason, progress: first.progress, counted: false, attempt: 0 })} -->\nResumed.`;
const second = decide(snap([...comments, { author: 'owner', createdAt: ago(2), body: relaunch }]));
console.log(`${first.action} ${first.progress}`);
console.log(second.action);
EOF
oneway=$(grep -l '"action":"one-way"' "$SCN"/comment.* 2>/dev/null | head -1 || true)
e2e=$(SUPERVISOR="$ROOT/core/bin/supervisor.mjs" ONE_WAY="$oneway" node "$WORK/e2e.mjs" 2>&1 || true)
eq "TC-020 once merged, the first supervisor pass relaunches at the stopping stage" "$(sed -n 1p <<<"$e2e")" "relaunch implement/1"
check "TC-020 the second pass relaunches nothing" test "$(sed -n 2p <<<"$e2e")" != relaunch

scn tc008-fails
fix <<<'printf "#!/usr/bin/env bash\necho fixed\n" >agent/tests/run.sh'
: >"$SCN/agent-fails"
repair 8
check "TC-008 a one-way fix that fails the suite leaves no pull request to the owner" nope pr_opened

scn tc009-both
fix <<'EOF'
printf '#!/usr/bin/env bash\necho fixed\n' >agent/tests/run.sh
mkdir -p .factory/local; echo 'refresh the token first' >.factory/local/notes.txt
EOF
repair 8
body=$(cat "$SCN/pr-body" 2>/dev/null || true)
check "TC-009 a path match is listed by path" has "$body" 'agent/tests/run\.sh.*by path'
check "TC-009 a content match is listed by content" has "$body" '\.factory/local/notes\.txt.*by content'
check "TC-009 and the fix is not merged" nope merged

scn tc010
fix <<<'printf "fn auth() {}\n// token check\nlet token = 1;\n" >server/src/auth.rs'
repair 7
body=$(cat "$SCN/pr-body" 2>/dev/null || true)
check "TC-010 a fix adding token in server code is not merged" nope merged
check "TC-010 its pull request is opened" pr_opened
check "TC-010 the body lists server/src/auth.rs by content" has "$body" 'server/src/auth\.rs.*by content'

scn tc010-removed
fix <<<'printf "fn auth() {}\n" >server/src/auth.rs'
repair 7
check "TC-010 a fix that only removes the word token is merged" merged

echo "sensitive paths stay refused"
scn tc012
fix <<'EOF'
echo 'fn x() { fixed }' >server/tests/x.rs
mkdir -p .github/workflows; echo 'on: push' >.github/workflows/ci.yml
EOF
repair 7
eq "TC-012 no commit with the CI file reaches origin" "$(git --git-dir="$SCN/origin.git" log --all --format=%H -- .github/workflows/ci.yml)" ""
check "TC-012 no pull request is opened" nope pr_opened
check "TC-012 nothing is merged" nope merged
check "TC-012 the agent is told the path is refused" hasF "$(prompt 2)" ".github/workflows/ci.yml"

scn tc012-one-way
fix <<'EOF'
printf '#!/usr/bin/env bash\necho fixed\n' >agent/tests/run.sh
mkdir -p .github/workflows; echo 'on: push' >.github/workflows/ci.yml
EOF
repair 8
check "TC-012 a one-way fix with a CI file is still refused: no pull request" nope pr_opened

scn tc012-local
fix <<'EOF'
echo 'fn x() { fixed }' >server/tests/x.rs
mkdir -p .factory/local; echo 'true' >.factory/local/x.sh
EOF
repair 7
check "TC-012 a change to .factory/local/x.sh is accepted and merged" merged

scn tc012-dependency
fix <<'EOF'
echo 'fn x() { fixed }' >server/tests/x.rs
echo '{}' >package.json
EOF
repair 7
check "TC-012 a dependency file is refused: no pull request" nope pr_opened

echo "documentation"
section=$(awk '/^## Supervisor and repair/ {f = 1; next} /^## / {f = 0} f' "$ROOT/core/docs/WORKFLOW.md")
check "TC-021 the section says a repair works with the issue's component" grep -qiF "issue's component" <<<"$section"
check "TC-021 the section says an issue not yet bound to a component is repaired in the shared paths" \
  test -n "$(grep -iF 'not yet bound to a component' <<<"$section" | grep -iF 'shared paths')"
check "TC-021 the section says a repair touching a one-way path or content waits for the owner" \
  test -n "$(grep -iF 'one-way path or content' <<<"$section" | grep -iE 'waits for the owner|owner merges|owner.s merge')"
check "TC-021 the section says the issue is relaunched once the one-way repair is merged" \
  test -n "$(grep -iF 'one-way' <<<"$section" | grep -iE 'relaunch')"
sentence="Repairs in a monorepo can edit and test the issue's component; a repair that touches a one-way path or content waits for the owner instead of merging."
check "TC-022 a changelog entry has the sentence of the change" grep -qF "$sentence" <(cat "$ROOT/CHANGELOG.md" "$ROOT"/changelog.d/*.md 2>/dev/null)

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
