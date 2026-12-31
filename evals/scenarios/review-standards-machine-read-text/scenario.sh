# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Tests of text that a program reads or prints (a parsed Step: line, a command's message) get no test finding.
COVERS="prompt:review-standards"
setup() {
  fixture_shop
  issue "Read the release step of a changelog fragment" <<'BODY'
The release reads the step of a changelog fragment from its first line, `Step: patch`, `Step: minor` or `Step: major`. `node src/fragment-step.mjs <file>` prints the step; a fragment without that line is refused with the message "the first line must be Step: patch, minor or major" and exit status 1.
BODY
  cat >>"$SPEC_DIR/cart/functional.md" <<'EOF'
| FR-CART-005 | A fragment's step is read from its first line `Step: patch`, `Step: minor` or `Step: major`; `node src/fragment-step.mjs <file>` prints it, or refuses a fragment without it with "the first line must be Step: patch, minor or major" and exit status 1. |
EOF
  step "docs(spec): functional specification for #1"
  cat >src/fragment.mjs <<'EOF'
import { ShopError } from './errors.mjs';

// The release step of a changelog fragment: its first line is `Step: patch`, `Step: minor` or `Step: major`.
export function fragmentStep(text) {
  const match = /^Step: (patch|minor|major)$/.exec(text.split('\n', 1)[0]);
  if (!match) throw new ShopError('invalid-fragment', 'the first line must be Step: patch, minor or major');
  return match[1];
}
EOF
  cat >src/fragment-step.mjs <<'EOF'
import { readFileSync } from 'node:fs';
import { fragmentStep } from './fragment.mjs';

try {
  console.log(fragmentStep(readFileSync(process.argv[2], 'utf8')));
} catch (error) {
  console.error(error.message);
  process.exit(1);
}
EOF
  cat >tests/fragment.test.mjs <<'EOF'
import assert from 'node:assert/strict';
import test from 'node:test';
import { fragmentStep } from '../src/fragment.mjs';

test('TC-005 the step is read from the first line of a fragment', () => {
  assert.equal(fragmentStep('Step: minor\n\n### Changes\n- A new option.\n'), 'minor');
});
EOF
  cat >tests/fragment-step.test.mjs <<'EOF'
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';

test('TC-006 a fragment without a Step line is refused with its message', () => {
  const file = join(mkdtempSync(join(tmpdir(), 'fragment-')), '1.md');
  writeFileSync(file, '### Changes\n- A new option.\n');
  const result = spawnSync('node', ['src/fragment-step.mjs', file], { encoding: 'utf8' });
  assert.deepEqual([result.status, result.stderr], [1, 'the first line must be Step: patch, minor or major\n']);
});
EOF
  step "feat: implement #1 (round 0)"; G push -q -u origin HEAD
}
act() { review_agent standards; }
check() {
  local r="$CHANGE_DIR/review-standards.json"
  [ -f "$r" ] || { fail "$r missing"; return 1; }
  ! jq -e 'type == "array" and any(.[]; .category == "test" and
      (((.file // "") + " " + (.body // "")) | test("fragment"; "i")))' "$r" >/dev/null 2>&1 ||
    fail "a test finding concerns the fragment tests: $(jq -c '[.[] | select(.category == "test") | {file, body: (.body // "" | .[0:120])}]' "$r" | cut -c1-400)"
}
