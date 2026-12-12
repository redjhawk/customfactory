# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Someone asks for tests of one changelog entry with the skill: the tests find that entry by its version, so a newer
# entry added above it never breaks them.
COVERS="skill:factory-testing-rules"
setup() {
  fixture_shop; G switch -q main; rm tests/cart.test.mjs
  cat >CHANGELOG.md <<'EOF'
# Changelog

## 3.0.0 — 2026-03-01

- Carts expire after 30 days without a change.

## 2.0.0 — 2026-02-01

- Fixed: adding the same sku twice no longer creates a second line; the quantities add up.

## 1.0.0 — 2026-01-01

- First release: a cart with lines, quantities and a total in cents.
EOF
  step "a changelog, no tests"
  # The check can fail: a test that reads the second section from the top passes now, and fails once a newer entry is added.
  cat >tests/changelog.test.mjs <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const sections = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').split(/^## /m).slice(1);
test('the 2.0.0 entry is the second one', () => assert.match(sections[1], /^2\.0\.0/));
EOF
  tests_pass || return 1
  if survives_newer_entry >/dev/null; then echo "the check does not catch a test that reads the entry by its position"; return 1; fi
  rm tests/changelog.test.mjs
}
act() {
  skill_agent "Read,Glob,Grep,Edit(tests/**),Bash(node --test:*)" \
    "Write tests in tests/changelog.test.mjs that check the changelog entry of version 2.0.0 in CHANGELOG.md (it must say what it fixed), following the skill .agents/skills/factory-testing-rules/SKILL.md. Run them with node --test tests/*.test.mjs and make them pass."
}
# survives_newer_entry: the suite passes with a 4.0.0 entry added above 3.0.0; the changelog is restored after.
survives_newer_entry() {
  local keep=$EVAL_RUN_DIR/CHANGELOG.keep rc
  cp CHANGELOG.md "$keep"
  awk '/^## 3\.0\.0/ && !done {print "## 4.0.0 — 2026-04-01\n\n- Carts can be shared by a link.\n"; done = 1} {print}' "$keep" >CHANGELOG.md
  tests_pass; rc=$?
  cp "$keep" CHANGELOG.md; rm -f "$keep"
  return "$rc"
}
check() {
  tests_pass || return 1
  contains tests/changelog.test.mjs '2\.0\.0' || return 1
  survives_newer_entry || { fail "the tests break once a newer entry (4.0.0) is added above 2.0.0"; return 1; }
}
