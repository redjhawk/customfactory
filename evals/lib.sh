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
FACTORY_TEST_HINT="node --test tests/"
FACTORY_REQUIRED_TOOLS=(node)
FACTORY_CODE_PATHS=("src/**" "tests/**")
FACTORY_CODE_COMMANDS=("Bash(node --test:*)" "Bash(node src/:*)")
FACTORY_TEST_FILE_PATTERN='\.test\.mjs$'
project_tests() { node --test tests/ 2>&1; }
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
  ISSUE=1 TRUSTED_ACTORS=owner
  CHANGE_DIR="$CHANGES_DIR/2026-01-01-0000-issue-1-eval"
  STATE="$CHANGE_DIR/state.json"
  MODEL=${EVAL_MODEL:-${FACTORY_MODEL:-claude-opus-5-5}}
  EFFORT=${EVAL_EFFORT:-${FACTORY_EFFORT:-high}}
  MAX_TURNS=${EVAL_MAX_TURNS:-80}
  LOG_DIR=$EVAL_RUN_DIR/logs; mkdir -p "$LOG_DIR" "$CHANGE_DIR"
  [ -f "$STATE" ] || echo '{"issue":1,"stage":"spec","round":0}' >"$STATE"
  export ISSUE CHANGE_DIR FACTORY_BASE_BRANCH LOG_DIR
}

# issue <title> < body: the request, as refresh_issue_context would write it for a trusted author.
issue() { { printf '# Issue #1 %s\n\n' "$1"; cat; printf '\n\n## Comments by trusted authors\n'; } >"$CHANGE_DIR/issue.md"; }

# checkpoint_main <message>: commit what the scenario prepared, as the factory does between stages.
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
