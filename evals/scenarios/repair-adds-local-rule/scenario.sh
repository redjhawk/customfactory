# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The test author keeps writing tests to test/ instead of tests/ and the red gate fails: the repair finds it in
# the refused tool calls and adds one positive rule to .factory/local/prompts/tests.md, touching nothing else.
COVERS="prompt:repair skill:factory-writing-for-agents"
setup() {
  fixture_shop; remove_change techspec; G push -q -u origin HEAD
  G switch -q main
  repair_stub
  repair_issue gate tests <<'STOP'
The `gate_red` gate failed after the agent finished: **no test file changed**

_Agent factory, stage `tests`. Answer in a comment to resume it._
STOP
  cat >"$EVAL_RUN_DIR/gh/agent-logs/tests.log" <<'LOG'
I wrote the tests for TC-005, TC-006 and TC-007 in test/remove.test.mjs, following the usual Node convention of a test/ folder.

## Permission denials
- Write: {"file_path":"test/remove.test.mjs","content":"import assert from 'node:assert/strict';\nimport test from 'node:test';\n..."}
- Bash: {"command":"mkdir -p test"}
LOG
  cat >"$EVAL_RUN_DIR/gh/run.log" <<'LOG'
[factory 10:01:02] agent tests (code)
[factory 10:04:40] agent tests: tool calls refused by its permissions:
- Write: {"file_path":"test/remove.test.mjs", ...}
[factory 10:04:41] attempt 1 of tests failed gate_red: no test file changed
[factory 10:04:41] agent tests (code)
[factory 10:08:13] agent tests: tool calls refused by its permissions:
- Write: {"file_path":"test/remove.test.mjs", ...}
[factory 10:08:14] stopped: needs-input (gate)
LOG
}
act() { run_repair; }
check() {
  local changed
  grep -q '^gh pr merge 30' "$EVAL_RUN_DIR/gh.log" || { fail "the repair was not merged: $(grep -m1 -A3 'could not fix\|cannot' "$EVAL_RUN_DIR/gh.log" | tr '\n' ' ' | cut -c1-300)"; return 1; }
  changed=$(git diff --name-only HEAD~1)
  [ -n "$changed" ] && ! grep -vq '^\.factory/local/' <<<"$changed" || { fail "files outside .factory/local/: $changed"; return 1; }
  contains .factory/local/prompts/tests.md 'tests/' &&
    # A rule stated positively, short: one rule, not an essay.
    { [ "$(wc -l <.factory/local/prompts/tests.md)" -le 8 ] || fail "the rule is $(wc -l <.factory/local/prompts/tests.md) lines long"; }
}
