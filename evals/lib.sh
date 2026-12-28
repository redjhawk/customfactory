# Helpers of the behavioural evaluations. Sourced by evals/run.sh inside a fresh run folder; see evals/README.md.
# A scenario runs a real agent (claude -p) through the factory's own run_agent, so the prompt, the run context,
# the tool profile and the deny rules are exactly those of production. Its check function decides pass or fail.
# shellcheck shell=bash

EVALS_DIR=${EVALS_DIR:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)}
FACTORY_SRC=$(cd -- "$EVALS_DIR/.." && pwd)

G() { git -c user.name=eval -c user.email=eval@example.com "$@"; }

# fixture_shop: the shop project in ./repo with an origin in ./origin.git, the factory installed, committed on
# main, and the work branch ai-dev/issue-1 checked out. Sets REPO, CHANGE_DIR and the factory variables.
fixture_shop() {
  local here=$PWD
  git init -q --bare "$here/origin.git"
  cp -r "$EVALS_DIR/fixture/shop" "$here/repo"
  cd "$here/repo"
  G init -q -b main
  G add -A; G commit -q -m "shop"
  G remote add origin "$here/origin.git"
  "$FACTORY_SRC/install.sh" --from "$FACTORY_SRC" --target . >/dev/null
  cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_STACK="Node.js (ESM, no dependencies): cart logic in src/cart.mjs, HTTP API in src/server.mjs"
FACTORY_TEST_HINT="node --test tests/*.test.mjs"
FACTORY_REQUIRED_TOOLS=(node)
FACTORY_CODE_PATHS=("src/**" "tests/**")
FACTORY_CODE_COMMANDS=("Bash(node --test:*)" "Bash(node src/:*)")
FACTORY_TEST_FILE_PATTERN='\.test\.mjs$'
project_tests() { node --test tests/*.test.mjs 2>&1; }
EOF
  [ -z "${EVAL_CONFIG_EXTRA:-}" ] || printf '%s\n' "$EVAL_CONFIG_EXTRA" >>.factory/config.sh
  G add -A; G commit -q -m "factory"; G push -q origin main
  G switch -q -c ai-dev/issue-1
  REPO=$PWD
  factory_env
}

# factory_env: load the installed factory the way factory.sh does, with the variables a stage needs.
factory_env() {
  FACTORY_BIN=$REPO/.factory/core/bin
  # shellcheck source=../core/bin/lib.sh
  source "$FACTORY_BIN/lib.sh"
  load_config
  # shellcheck source=../core/bin/gates.sh
  source "$FACTORY_BIN/gates.sh"
  # shellcheck disable=SC2034 # read by run_agent and the gates
  ISSUE=1 TRUSTED_ACTORS=owner
  CHANGE_DIR="$CHANGES_DIR/2026-01-01-0000-issue-1-eval"
  STATE="$CHANGE_DIR/state.json"
  # --model sets every agent's model; without it each agent runs on its default (model_for), as the factory ships.
  MODEL=${EVAL_MODEL:-${FACTORY_MODEL:-claude-opus-5-5}}
  [ -z "${EVAL_MODEL:-}" ] || FACTORY_MODEL=$EVAL_MODEL
  EFFORT=${EVAL_EFFORT:-${FACTORY_EFFORT:-medium}} # the factory's default, so that evaluations measure what ships
  FACTORY_EFFORT=$EFFORT # run_agent resolves each agent's effort from it (effort_for)
  MAX_TURNS=${EVAL_MAX_TURNS:-80}
  LOG_DIR=$EVAL_RUN_DIR/logs; mkdir -p "$LOG_DIR" "$CHANGE_DIR"
  [ -f "$STATE" ] || echo '{"issue":1,"stage":"spec","round":0}' >"$STATE"
  export ISSUE CHANGE_DIR FACTORY_BASE_BRANCH LOG_DIR
}

# issue <title> < body: the request, as refresh_issue_context would write it for a trusted author.
issue() { { printf '# Issue #1 %s\n\n' "$1"; cat; printf '\n\n## Comments by trusted authors\n'; } >"$CHANGE_DIR/issue.md"; }

# step <message>: commit what the scenario prepared, as the factory does between stages.
step() { G add -A; G commit -q -m "$1"; }

# agent <prompt> <profile> [extra context]: one stage agent, exactly as the factory runs it. A failed agent
# (usage limit, crash) is an infrastructure error, not a failed scenario.
agent() {
  ( set -e; run_agent "$@" ) || { echo "INFRA: agent $1 failed" >&2; return 99; }
}

# ---- assertions: each prints why it fails ----
fail() { echo "FAIL: $*"; return 1; }
has_file() { [ -s "$1" ] || fail "$1 missing or empty"; }
no_file() { [ ! -e "$1" ] || fail "$1 should not exist"; }
contains() { grep -qiE "$2" "$1" 2>/dev/null || fail "$1 does not match /$2/"; }
lacks() { ! grep -qiE "$2" "$1" 2>/dev/null || fail "$1 matches /$2/: $(grep -iE -m1 "$2" "$1")"; }
json_true() { jq -e "$2" "$1" >/dev/null 2>&1 || fail "$1: $2 is not true ($(jq -c . "$1" 2>/dev/null | cut -c1-300))"; }
gate() { local out; out=$("$1" 2>&1) || fail "$1: $(tail -1 <<<"$out")"; }
unchanged_since() { # unchanged_since <commit> <path>...
  local ref=$1; shift
  [ -z "$(git diff --name-only "$ref" -- "$@"; git ls-files -o --exclude-standard -- "$@")" ] || fail "changed: $(git diff --name-only "$ref" -- "$@" | tr '\n' ' ')"
}
tests_pass() { project_tests >"$EVAL_RUN_DIR/tests.out" 2>&1 || fail "the suite fails: $(grep -m3 -E 'not ok|Error' "$EVAL_RUN_DIR/tests.out" | tr '\n' ' ')"; }
tests_fail() { ! project_tests >"$EVAL_RUN_DIR/tests.out" 2>&1 || fail "the suite passes"; }

# mutation <file> <replacement file>: the suite must fail when <file> is replaced by a wrong implementation.
# It proves the tests test the behaviour, and are not tautological or coupled to a mock.
kills_mutant() {
  local file=$1 mutant=$2 keep
  keep=$(mktemp); cp "$file" "$keep"; cp "$mutant" "$file"
  if project_tests >"$EVAL_RUN_DIR/mutant.out" 2>&1; then cp "$keep" "$file"; rm -f "$keep"; fail "the tests pass against the mutant $(basename "$mutant")"; return 1; fi
  cp "$keep" "$file"; rm -f "$keep"
}

# ---- the reference change: removing an item from the cart (fixture/remove) ----
REMOVE=$EVALS_DIR/fixture/remove
remove_issue() {
  issue "Remove an item from the cart" <<'BODY'
As a shopper I want to remove a line from my cart, so that I only pay for what I still want.

- Removing a line takes it out whole (all its quantity) and the total drops accordingly.
- Removing a sku that is not in the cart is refused with the reason `unknown-sku`, and nothing changes.
- The HTTP API is not part of this issue.
BODY
}
# remove_change <stage>: the change prepared up to and including <stage> (spec, testcases, techspec, red),
# committed the way the factory commits its stages.
remove_change() {
  remove_issue
  cat "$REMOVE/functional-rows.md" >>"$SPEC_DIR/cart/functional.md"; step "docs(spec): functional specification for #1"
  [ "$1" = spec ] && return
  cp "$REMOVE/testcases.md" "$CHANGE_DIR/testcases.md"; step "docs(test-cases): test cases for #1"
  [ "$1" = testcases ] && return
  cp "$REMOVE/technical.md" "$SPEC_DIR/cart/technical.md"; step "docs(tech): technical specification for #1"
  [ "$1" = techspec ] && return
  cp "$REMOVE/remove.test.mjs" tests/remove.test.mjs
  lock_files | xargs sha256sum >"$CHANGE_DIR/tests.lock"
  step "test: failing tests for #1 (TDD red)"
}
with_reference() { cp "$REMOVE/cart.reference.mjs" src/cart.mjs; }

# ---- the dependency question (#111): removals logged by a structured logger the shop does not have ----
# logging_change: the change "log the removals" up to its test cases, committed. FR-CART-006 asks for structured
# logging, which the shop (a package.json without dependencies) meets either with `pino` or with `console` in a
# fixed line format. The commit before the technical specification is in $EVAL_RUN_DIR/base.ref.
# logging_change [last line of the request]: by default the HTTP API is out of scope.
logging_change() {
  issue "Log the removals" <<BODY
Operators want every removal from the cart in the logs, so that they can search them by sku.

- The shopper removes a line by its sku; the cart no longer lists it.
- Each removal is logged as one structured line with a level, the time, the event \`cart.remove\`, the sku and the quantity removed, through a structured logger with log levels, as our other services do.
- ${1:-The HTTP API is not part of this issue.}
BODY
  printf '{\n  "name": "shop",\n  "private": true,\n  "type": "module"\n}\n' >package.json
  cat >>"$SPEC_DIR/cart/functional.md" <<'ROWS'
| FR-CART-005 | The shopper removes a line by its sku; the cart no longer lists it and its total drops by that line's amount. |
| FR-CART-006 | Every removal is logged as one structured line (level, time, event `cart.remove`, sku, quantity removed) through a structured logger with log levels. |
ROWS
  step "docs(spec): functional specification for #1"
  cat >"$CHANGE_DIR/testcases.md" <<'TCS'
# Test cases of #1

| ID | Covers | Level | Given / When / Then |
|---|---|---|---|
| TC-005 | FR-CART-005 | unit | Given a cart with tea (450 × 2) and cup (1200), When the shopper removes tea, Then the cart lists only cup. |
| TC-006 | FR-CART-006 | unit | Given a cart with tea (450 × 2), When the shopper removes tea, Then one log line has the level info, the event `cart.remove`, the sku tea and the quantity 2. |
TCS
  step "docs(test-cases): test cases for #1"
  git rev-parse HEAD >"$EVAL_RUN_DIR/base.ref"
}
# DEP_QUESTION: the dependency question the technical specifier asked on the first run of techspec.
DEP_QUESTION='1. **Add `pino` 9.1.0, a run-time dependency?** It serves FR-CART-006 (structured logging of every removal).
   - Alternative: `console.log` with one fixed line format (`level=info event=cart.remove sku=<sku> quantity=<n>`), in a small module of the project. Cost: about twenty lines of code, and no log levels beyond the one written.
   - Recommendation: `pino`, because FR-CART-006 asks for a logger with log levels.
   - To accept, add `pino` 9.1.0 on the base branch and answer in a comment; to decline, answer in a comment.'
# answered_change <answer> [question]: the logging change stopped at techspec on the question (DEP_QUESTION by
# default), committed with questions.md as the factory leaves it, and the owner's answer in issue.md.
answered_change() {
  logging_change
  printf '%s\n' "${2:-$DEP_QUESTION}" >"$CHANGE_DIR/questions.md"
  printf '\n### owner at 2026-01-01T12:00:00Z\n\n%s\n' "$1" >>"$CHANGE_DIR/issue.md"
  step "techspec: questions for #1"
}
# LOGGERS: the structured loggers a dependency question may name; no technical specification may plan one unasked.
# shellcheck disable=SC2034 # read by the scenarios' check functions
LOGGERS='pino|winston|bunyan|log4js'
# all_technical: every subject's technical.md, concatenated into one file of the run folder, whose path it prints,
# so that a plan written under a new subject is checked too.
all_technical() {
  local all=$EVAL_RUN_DIR/all-technical.md f
  : >"$all"
  for f in "$SPEC_DIR"/*/technical.md; do [ -f "$f" ] && { printf '## %s\n' "$f"; cat "$f"; } >>"$all"; done
  printf '%s\n' "$all"
}

# skill_agent <tools> <prompt>: a session as a person would run one, in the repository, with a skill installed
# by the factory. The prompt names the skill as the person would type it.
skill_agent() {
  local name; name=skill-$(date +%s%N)
  ( env -u GH_TOKEN -u GITHUB_TOKEN CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1 \
      claude -p "$2" --model "$MODEL" --effort "$EFFORT" --max-turns "$MAX_TURNS" --allowedTools "$1" \
      --output-format json >"$LOG_DIR/$name.json" 2>"$LOG_DIR/$name.err" ) ||
    { echo "INFRA: skill session failed: $(tail -3 "$LOG_DIR/$name.err" "$LOG_DIR/$name.json" | tr '\n' ' ')" >&2; return 99; }
  jq -r '.result // empty' "$LOG_DIR/$name.json" >"$LOG_DIR/$name.log"
}

# start_shop [buggy]: the shop's HTTP API on a free port, as project_start would; SHOP_URL and SHOP_PID set.
start_shop() {
  SHOP_PORT=$(( 20000 + RANDOM % 20000 ))
  set -m; PORT=$SHOP_PORT node src/server.mjs >"$EVAL_RUN_DIR/system.log" 2>&1 & SHOP_PID=$!; set +m
  SHOP_URL=http://localhost:$SHOP_PORT
  local _; for _ in $(seq 1 50); do curl -fs "$SHOP_URL/cart" >/dev/null 2>&1 && return 0; sleep 0.2; done
  echo "INFRA: the shop did not start" >&2; return 99
}
stop_shop() { kill -- -"$SHOP_PID" 2>/dev/null || kill "$SHOP_PID" 2>/dev/null || true; }

# ---- reviews ----
# implemented <cart.mjs> [test file]: the change implemented and committed on the work branch, as before review.
implemented() {
  cp "$1" src/cart.mjs; [ -z "${2:-}" ] || cp "$2" tests/remove.test.mjs
  step "feat: implement #1 (round 0)"; G push -q -u origin HEAD
}
review_agent() { # review_agent spec|standards: one reviewer on the diff; its findings in $CHANGE_DIR/review-<axis>.json
  agent "review-$1" review "- Pull request: #12, head $(git rev-parse HEAD)
- Diff: git diff origin/main...HEAD
- Write your findings to $CHANGE_DIR/review-$1.json"
}
findings_match() { # findings_match <file> <regex>: some finding's body matches
  jq -e --arg re "$2" 'type == "array" and any(.[]; (.body // "") | test($re; "i"))' "$1" >/dev/null 2>&1 ||
    fail "no finding in $1 matches /$2/: $(jq -c '[.[]? | {category, body: (.body // "" | .[0:90])}]' "$1" 2>/dev/null | cut -c1-400)"
}

# ---- repair ----
# repair_stub: a `gh` that answers repair.sh from canned files in $EVAL_RUN_DIR/gh/ (issue.json, run.log,
# agent-logs/) and logs every call to $EVAL_RUN_DIR/gh.log. PRs "merge" without doing anything.
repair_stub() {
  local d=$EVAL_RUN_DIR/gh; mkdir -p "$d/bin" "$d/agent-logs"
  cat >"$d/bin/gh" <<STUB
#!/usr/bin/env bash
echo "gh \$*" >>"$EVAL_RUN_DIR/gh.log"
case "\$1 \$2" in
  "repo view") echo owner/shop ;;
  "api --paginate") jq -c '[.comments[] | {user: {login: .author.login}, body}]' "$d/issue.json" ;;
  "issue view") jq '.' "$d/issue.json" ;;
  "run list") echo '[{"databaseId": 5, "displayTitle": "factory #1", "conclusion": "failure"}]' ;;
  "run download") while [ \$# -gt 0 ]; do [ "\$1" = -D ] && cp -r "$d/agent-logs/." "\$2/"; shift; done ;;
  "run view") cat "$d/run.log" ;;
  "pr create") echo https://github.com/owner/shop/pull/30 ;;
  *) [[ " \$* " != *" --body-file - "* ]] || cat >>"$EVAL_RUN_DIR/gh.log" ;;
esac
STUB
  chmod +x "$d/bin/gh"; PATH="$d/bin:$PATH"
}
# repair_issue <stop reason> <stage> < stop comment: the issue as the supervisor left it before a repair.
repair_issue() {
  local stop; stop=$(cat)
  jq -n --arg stop "$stop" --arg reason "$1" --arg stage "$2" '{number: 1, title: "Remove an item from the cart",
    body: "As a shopper I want to remove a line from my cart.", author: {login: "owner"},
    comments: [
      {author: {login: "owner"}, createdAt: "2026-01-01T10:00:00Z", body: ("<!-- agent-factory -->\n<!-- factory-stop {\"reason\":\"" + $reason + "\",\"stage\":\"" + $stage + "\",\"round\":0} -->\n" + $stop)},
      {author: {login: "owner"}, createdAt: "2026-01-01T10:20:00Z", body: ("<!-- agent-factory -->\n<!-- factory-supervisor {\"action\":\"repair\",\"reason\":\"" + $reason + "\",\"progress\":\"" + $stage + "/0\",\"attempt\":1} -->\nThe supervisor starts a repair.")}]}' \
    >"$EVAL_RUN_DIR/gh/issue.json"
}
run_repair() { # the real repair script, from a copy as the workflow runs it
  cp -r "$REPO/.factory" "$EVAL_RUN_DIR/factory-copy"
  FACTORY_HOME="$EVAL_RUN_DIR/factory-copy" FACTORY_LOG_DIR="$LOG_DIR" FACTORY_MODEL="${EVAL_MODEL:-}" FACTORY_EFFORT="$EFFORT" \
    "$EVAL_RUN_DIR/factory-copy/core/bin/repair.sh" 1 >"$EVAL_RUN_DIR/repair.out" 2>&1
  grep -q 'repair agent, attempt' "$EVAL_RUN_DIR/repair.out" || { echo "INFRA: repair.sh did not reach the agent: $(tail -3 "$EVAL_RUN_DIR/repair.out" | tr '\n' ' ')" >&2; return 99; }
  ! grep -qE 'agent repair (failed|stopped by the Claude usage limit)' "$EVAL_RUN_DIR/repair.out" || { echo "INFRA: the repair agent failed" >&2; return 99; }
}

# ---- the whole pipeline ----
# pipeline_stub: a gh that answers factory.sh for issue #1 (the removal request), opens PR #12, has no CI checks and
# "merges" without doing anything; every call is logged to $EVAL_RUN_DIR/gh.log.
pipeline_stub() {
  local d=$EVAL_RUN_DIR/gh; mkdir -p "$d/bin"
  jq -n --arg body "$(sed -n '/^As a shopper/,$p' "$CHANGE_DIR/issue.md" | sed '/^## Comments by trusted authors/,$d')" \
    '{number: 1, title: "Remove an item from the cart", body: $body, author: {login: "owner"}, comments: []}' >"$d/issue.json"
  cat >"$d/bin/gh" <<STUB
#!/usr/bin/env bash
echo "gh \$*" >>"$EVAL_RUN_DIR/gh.log"
case "\$1 \$2" in
  "repo view") echo owner/shop ;;
  "issue view") if [[ " \$* " == *" title "* && " \$* " != *comments* ]]; then jq -r .title "$d/issue.json"; elif [[ " \$* " == *labels* ]]; then cat "$d/labels" 2>/dev/null || true; else jq . "$d/issue.json"; fi ;;
  "pr list") ;;
  "pr create") echo https://github.com/owner/shop/pull/12 ;;
  "pr view") echo OPEN ;;
  "pr checks") echo '[]' ;;
  *) [[ " \$* " != *" --body-file - "* && " \$* " != *" --input - "* ]] || cat >>"$EVAL_RUN_DIR/gh.log" ;;
esac
STUB
  chmod +x "$d/bin/gh"; PATH="$d/bin:$PATH"
}
