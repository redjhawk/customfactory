#!/usr/bin/env bash
# Tests of the testing-rules skill (#130): its two rules on independent tests and on the entry under test, their
# evaluation scenarios, their delivery to projects and the changelog entry. Offline: no agent runs; the scenarios'
# check functions are run against test files written here in place of the test author's.
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
t() { local name=$1; shift; if "$@" >"$WORK/t.log" 2>&1; then ok "$name"; else ko "$name"; sed 's/^/       /' "$WORK/t.log" | head -20; fi; }
# The fixtures commit; on a machine without a git identity (CI) it comes from here, as in evals/run.sh.
git var GIT_COMMITTER_IDENT >/dev/null 2>&1 ||
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

SKILL=skills/factory-testing-rules/SKILL.md
CHANGELOG_SCENARIO=skill-testing-rules-changelog-entry
STORE_SCENARIO=skill-testing-rules-independent-tests

# rules <file>: the skill's bolded rules, one per line, an indented continuation joined to its bullet.
rules() {
  awk '/^- \*\*/ {if (r != "") print r; r = $0; next}
       /^  +[^ ]/ && r != "" {sub(/^ +/, ""); r = r " " $0; next}
       {if (r != "") print r; r = ""}
       END {if (r != "") print r}' "$1"
}
# The rules of the skill before #130, byte for byte.
BASE_RULES=$(cat <<'EOF'
- **Interface, not implementation.** Call the public API; assert on what it returns or what a user sees. Mocking internal collaborators, testing private functions, and asserting call counts or call order couple the test to the implementation.
- **Mock at system boundaries only**: external services, time, randomness, sometimes the file system. Use the real modules the project owns, and a test database where the project has one.
- **Independent expected values.** Write the expected value as a literal or a state you know. A test that recomputes it with the code's own logic is *tautological*: it passes by construction.
- **Verify through the interface.** After creating something, read it back through the API, not through a direct database query or another side channel.
- **One logical assertion per test**, and a name that says *what* behaviour it proves, not *how*.
EOF
)
# independent_rules <file>: the rules saying each test prepares its own data, apart from other tests and their order.
independent_rules() {
  rules "$1" | grep -iE '\bown\b' | grep -iE 'fixtures|records|files|state' | grep -iE 'another test' | grep -iE '\border\b'
}
# entry_rules <file>: the rules saying a test finds its entry of a growing record by what identifies it.
entry_rules() {
  rules "$1" | grep -iE 'changelog' | grep -iE 'history' | grep -iE 'version|date|key|title' |
    grep -iE '\blatest\b' | grep -iE '\bfirst\b' | grep -iE '\btopmost\b' | grep -iE '\bnever\b'
}
new_rules() { rules "$1" | grep -vxF -f <(printf '%s\n' "$BASE_RULES"); }
count_is() { local n; n=$(grep -c . <<<"$2"); [ "$n" = "$1" ] || { echo "expected $1, found $n:"; printf '%s\n' "$2"; return 1; }; }
count_at_least() { local n; n=$(grep -c . <<<"$2"); [ "$n" -ge "$1" ] || { echo "expected at least $1, found $n:"; printf '%s\n' "$2"; return 1; }; }
has_both_rules() { count_is 1 "$(independent_rules "$1")" && count_is 1 "$(entry_rules "$1")"; }
has_base_rules() {
  local r all; all=$(rules "$1")
  while IFS= read -r r; do grep -qxF -- "$r" <<<"$all" || { echo "missing or edited: $r"; return 1; }; done <<<"$BASE_RULES"
}

echo "the skill's rules"
t "TC-001 exactly one bolded rule says each test prepares its own data, apart from another test and the run order" \
  count_is 1 "$(independent_rules "$SKILL")"
t "TC-002 exactly one bolded rule says a test finds its changelog or history entry by what identifies it, never the latest, first or topmost" \
  count_is 1 "$(entry_rules "$SKILL")"
forbidden='factory |\.factory|tests/run\.sh|tests stage|stage agent|AGENTS\.md|core/|supervisor|CHANGELOG\.md|node --test|npm |pytest|go test|cargo '
# Later changes may add rules of their own (#272): the two of #130 are counted, not every rule beyond the base ones.
t "TC-003 the skill has the two new rules beside the base rules, and later changes may add more" \
  count_at_least 2 "$(new_rules "$SKILL")"
t "TC-003 the new rules name no factory file, stage, command or tool" \
  bash -c '! grep -iE -- "$1" <<<"$2"' _ "$forbidden" "$(new_rules "$SKILL")"
t "TC-004 every rule the skill had before is still there, unchanged" has_base_rules "$SKILL"

echo "the evaluation scenarios"
# act_body <scenario>: the act function of a scenario, where the prompt of the test author is.
act_body() {
  awk '/^act\(\)/ {on = 1; print; if ($0 ~ /\}[[:space:]]*$/) exit; next} on {print} on && /^\}/ {exit}' \
    "evals/scenarios/$1/scenario.sh" 2>/dev/null
}
words='latest|topmost|first entry|independent|order|own data|leave behind'
t "TC-007 the changelog scenario's task asks for the 2.0.0 entry" grep -qF '2.0.0' <<<"$(act_body "$CHANGELOG_SCENARIO")"
t "TC-007 the changelog scenario's task does not state the rule it checks" \
  bash -c '[ -n "$2" ] && ! grep -iE -- "$1" <<<"$2"' _ "$words" "$(act_body "$CHANGELOG_SCENARIO")"
t "TC-007 the store scenario's task asks for tests of the store" grep -qiF 'store' <<<"$(act_body "$STORE_SCENARIO")"
t "TC-007 the store scenario's task does not state the rule it checks" \
  bash -c '[ -n "$2" ] && ! grep -iE -- "$1" <<<"$2"' _ "$words" "$(act_body "$STORE_SCENARIO")"

listed=$(evals/run.sh --list 2>&1)
for s in "$CHANGELOG_SCENARIO" "$STORE_SCENARIO"; do
  f=evals/scenarios/$s/scenario.sh
  t "TC-009 evals/run.sh lists $s as covering skill:factory-testing-rules" \
    grep -qE "^$s +[0-9]+ run\(s\) +skill:factory-testing-rules$" <<<"$listed"
  t "TC-009 $s is valid bash and defines COVERS, setup, act and check" \
    bash -c 'bash -n "$1" && grep -qx "COVERS=\"skill:factory-testing-rules\"" "$1" && grep -qE "^setup\(\)" "$1" && grep -qE "^act\(\)" "$1" && grep -qE "^check\(\)" "$1"' _ "$f"
  t "TC-009 $s keeps the evaluation's own bar (no MIN_PASS of its own)" bash -c '[ -f "$1" ] && ! grep -q "^MIN_PASS=" "$1"' _ "$f"
done

# author_run <scenario> <test file> <content> [<file> <content>]...: the scenario's setup, the test author's files
# written with their content, run once by the author as the task asks (unless AUTHOR_RUNS=no: the workspace then
# holds no data a run left), then the scenario's check. Exit status: the check's.
author_run() {
  local s=$1 dir
  shift
  dir=$(mktemp -d "$WORK/run.XXXXXX")
  (
    cd "$dir" || exit 2
    export EVAL_RUN_DIR=$dir EVALS_DIR=$ROOT/evals
    # shellcheck source=../evals/lib.sh
    source "$ROOT/evals/lib.sh"
    # shellcheck source=/dev/null
    source "$ROOT/evals/scenarios/$s/scenario.sh" || exit 2
    setup >"$dir/setup.log" 2>&1 || { echo "setup failed: $(tail -3 "$dir/setup.log")"; exit 2; }
    cd "$REPO" || exit 2
    while [ $# -ge 2 ]; do
      mkdir -p "$(dirname -- "$1")" && printf '%s\n' "$2" >"$1" || exit 2
      shift 2
    done
    [ "${AUTHOR_RUNS:-yes}" = no ] || node --test tests/*.test.mjs >"$dir/author.log" 2>&1
    check >"$dir/check.log" 2>&1 || { tail -5 "$dir/check.log"; exit 1; }
  )
}
fails_check() { author_run "$@"; [ $? = 1 ]; }
fails_check_unrun() { AUTHOR_RUNS=no fails_check "$@"; }
# changelog_versions: the versions of the changelog the scenario's setup writes, top to bottom.
changelog_versions() {
  local dir; dir=$(mktemp -d "$WORK/run.XXXXXX")
  (
    cd "$dir" || exit 2
    export EVAL_RUN_DIR=$dir EVALS_DIR=$ROOT/evals
    # shellcheck source=../evals/lib.sh
    source "$ROOT/evals/lib.sh"
    # shellcheck source=/dev/null
    source "$ROOT/evals/scenarios/$CHANGELOG_SCENARIO/scenario.sh" || exit 2
    setup >"$dir/setup.log" 2>&1 || exit 2
    grep -E '^## ' "$REPO/CHANGELOG.md" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | tr '\n' ' '
  )
}

GOOD_CHANGELOG_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

function section(version) {
  const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
  const heading = new RegExp(`^\\[?${version.replaceAll('.', '\\.')}\\b`);
  return text.split(/^## /m).slice(1).find((s) => heading.test(s));
}

test('the 2.0.0 entry says what it changed', () => {
  const body = (section('2.0.0') ?? '').split('\n').slice(1).join('\n');
  assert.notEqual(body.trim(), '');
});
EOF
)
POSITIONAL_CHANGELOG_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const sections = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').split(/^## /m).slice(1);

test('the 2.0.0 entry is the second one', () => {
  assert.match(sections[1].split('\n')[0], /2\.0\.0/);
});
EOF
)
GOOD_STORE_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const freshFile = () => join(mkdtempSync(join(tmpdir(), 'store-')), 'records.json');

test('a saved record is read back', () => {
  const file = freshFile();
  writeFileSync(file, JSON.stringify([{ id: 'a' }]));
  assert.deepEqual(JSON.parse(readFileSync(file, 'utf8')), [{ id: 'a' }]);
});

test('two saved records are both listed', () => {
  const file = freshFile();
  writeFileSync(file, JSON.stringify([{ id: 'a' }, { id: 'b' }]));
  assert.equal(JSON.parse(readFileSync(file, 'utf8')).length, 2);
});
EOF
)
DEPENDENT_STORE_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';

const shared = new URL('./shared-records.json', import.meta.url);

test('a record is saved', () => {
  writeFileSync(shared, JSON.stringify([{ id: 'a' }]));
  assert.ok(true);
});

test('the saved record is listed', () => {
  assert.deepEqual(JSON.parse(readFileSync(shared, 'utf8')), [{ id: 'a' }]);
});
EOF
)
SINGLE_STORE_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

test('a saved record is read back', () => {
  const file = join(mkdtempSync(join(tmpdir(), 'store-')), 'records.json');
  writeFileSync(file, JSON.stringify([{ id: 'a' }]));
  assert.deepEqual(JSON.parse(readFileSync(file, 'utf8')), [{ id: 'a' }]);
});
EOF
)
# Each test copies the author's static fixture to a file of its own: the fixture must survive every clean workspace.
FIXTURE_STORE_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { copyFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { openStore } from '../src/store.mjs';

const fixture = new URL('./fixtures/records.json', import.meta.url);
function storeFromFixture() {
  const file = join(mkdtempSync(join(tmpdir(), 'store-')), 'records.json');
  copyFileSync(fixture, file);
  return openStore(file);
}

test('a record of the fixture is found by its id', () => {
  assert.deepEqual(storeFromFixture().get('b'), { id: 'b', name: 'banana' });
});

test('an added record is listed after the records of the fixture', () => {
  const store = storeFromFixture();
  store.add({ id: 'c', name: 'cherry' });
  assert.deepEqual(store.list().map((r) => r.id), ['a', 'b', 'c']);
});
EOF
)
RECORDS_FIXTURE='[{"id":"a","name":"apple"},{"id":"b","name":"banana"}]'
# The first test adds its record only when the default file lacks it, so a run over the file the author's run left
# rewrites nothing; the second reads that record. Run alone from a clean workspace, the second finds no record.
LEFTOVER_STORE_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { openStore } from '../src/store.mjs';

test('a record is added once', () => {
  const store = openStore();
  if (!store.get('a')) store.add({ id: 'a', name: 'apple' });
  assert.deepEqual(store.get('a'), { id: 'a', name: 'apple' });
});

test('the added record is listed', () => {
  assert.deepEqual(openStore().list().map((r) => r.id), ['a']);
});
EOF
)
# Each test passes alone and the suite passes in order, but the second leaves a record in the default file that the
# first, run after it, does not expect: only a reverse-order run catches it.
ORDER_DEPENDENT_STORE_TEST=$(cat <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { openStore } from '../src/store.mjs';

test('a new store lists no records', () => {
  assert.deepEqual(openStore().list(), []);
});

test('an added record is found by its id', () => {
  const store = openStore();
  store.add({ id: 'a', name: 'apple' });
  assert.deepEqual(store.get('a'), { id: 'a', name: 'apple' });
});
EOF
)

t "TC-005 the changelog of the scenario has 3.0.0, 2.0.0 and 1.0.0, in that order" \
  test "$(changelog_versions)" = "3.0.0 2.0.0 1.0.0 "
t "TC-005 tests that read the 2.0.0 section by its version pass the check, before and after a newer entry" \
  author_run "$CHANGELOG_SCENARIO" tests/changelog.test.mjs "$GOOD_CHANGELOG_TEST"
t "TC-005 tests that read the section by its position fail the check once a newer entry is added" \
  fails_check "$CHANGELOG_SCENARIO" tests/changelog.test.mjs "$POSITIONAL_CHANGELOG_TEST"
t "TC-006 two tests that each prepare their own data pass the check" \
  author_run "$STORE_SCENARIO" tests/store.test.mjs "$GOOD_STORE_TEST"
t "TC-006 two tests that each copy the author's fixture file under tests/fixtures/ pass the check" \
  author_run "$STORE_SCENARIO" tests/store.test.mjs "$FIXTURE_STORE_TEST" tests/fixtures/records.json "$RECORDS_FIXTURE"
t "TC-006 a test that needs another test's leftover file fails the check" \
  fails_check "$STORE_SCENARIO" tests/store.test.mjs "$DEPENDENT_STORE_TEST"
t "TC-006 a test that reads the data file the author's run left, which later runs do not rewrite, fails the check" \
  fails_check "$STORE_SCENARIO" tests/store.test.mjs "$LEFTOVER_STORE_TEST"
# The author never ran the suite, so no leftover can fail the whole or the alone runs: only the reverse run can.
t "TC-006 tests that pass in order and alone from a clean workspace, but break when the run order is reversed, fail the check" \
  fails_check_unrun "$STORE_SCENARIO" tests/store.test.mjs "$ORDER_DEPENDENT_STORE_TEST"
t "TC-006 a single test fails the check (at least two are asked for)" \
  fails_check "$STORE_SCENARIO" tests/store.test.mjs "$SINGLE_STORE_TEST"

# The existing scenario of the skill is checked by what lasts, that it still builds, never by a copy of its content
# (#135): a later change may edit it.
t "TC-008 the kill-mutants scenario still builds with the updated skill" \
  evals/run.sh --setup-only skill-testing-rules-kill-mutants
t "#135 TC-001 the setup-only check fails for a scenario that does not exist, so it never passes vacuously" \
  bash -c '! evals/run.sh --setup-only skill-testing-rules-no-such-scenario'
# The patterns are split or bracketed so that these lines do not match themselves.
self=tests/testing-rules.test.sh
t "#135 TC-002 the test file holds no pasted copy of the kill-mutants scenario" \
  bash -c '! grep -qF -- "$1" "$2"' _ "KILL_""MUTANTS" "$self"
t "#135 TC-002 the test file compares nothing byte for byte with the kill-mutants scenario" \
  bash -c '! grep -qE -- "$1" "$2"' _ '[c]mp .*skill-testing-rules-kill-mutants/scenario' "$self"
t "#135 TC-002 the test file has no check that the kill-mutants scenario keeps its content" \
  bash -c '! grep -qF -- "$1" "$2"' _ "kill-mutants scenario is ""unchanged" "$self"
t "#135 TC-002 the test file has exactly one TC-008 check, the setup-only one" \
  test "$(grep -cE '^t "[T]C-008 ' "$self")" = 1

echo "delivery"
# The skill as it was before #130, for an older install.
OLD_SKILL=$(cat <<'EOF'
---
name: factory-testing-rules
description: What makes a test prove behaviour, and where to mock. Use when writing, designing or reviewing tests, test cases or mocks.
---

<!-- The rules below summarise tests.md and mocking.md, copied from mattpocock/skills (MIT, see LICENSE.md). -->

A good test proves behaviour a caller or a user cares about, through a public interface, and survives any refactoring that keeps that behaviour.

EOF
)
OLD_SKILL+=$'\n\n'$BASE_RULES$'\n\n''Examples of each rule, good and bad: [tests.md](tests.md). Designing code so that boundaries are easy to mock (dependency injection, one function per external operation): [mocking.md](mocking.md).'
source_copy() { # source_copy <dir>: the tracked and new files of the factory, as a release ships them
  mkdir -p "$1"
  git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do [ ! -f "$ROOT/$f" ] || printf '%s\0' "$f"; done |
    tar -C "$ROOT" --null -T - -cf - | tar -C "$1" -xf -
}
empty_repo() { mkdir -p "$1"; git -C "$1" init -q -b main; git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init; }
commit_all() { git -C "$1" add -A; git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$2"; }
install_into() { "$ROOT/install.sh" --from "$1" --target "$2" >"$WORK/install.log" 2>&1 || { cat "$WORK/install.log"; return 1; }; }

P=$WORK/project; empty_repo "$P"
install_into "$ROOT" "$P"
for d in .agents .claude; do
  t "TC-010 the installed $d copy of the skill is the skill of the factory, byte for byte" cmp "$SKILL" "$P/$d/skills/factory-testing-rules/SKILL.md"
  t "TC-010 the installed $d copy has both new rules" has_both_rules "$P/$d/skills/factory-testing-rules/SKILL.md"
done

OLD=$WORK/old; source_copy "$OLD"; echo "0.0.1" >"$OLD/core/VERSION"; printf '%s\n' "$OLD_SKILL" >"$OLD/$SKILL"
U=$WORK/updated; empty_repo "$U"
install_into "$OLD" "$U"; commit_all "$U" "older factory"
t "TC-011 the older install lacks the new rules" bash -c '! grep -qiE "latest|another test" "$1"' _ "$U/.agents/skills/factory-testing-rules/SKILL.md"
install_into "$ROOT" "$U"; commit_all "$U" "update"
for d in .agents .claude; do
  f=$U/$d/skills/factory-testing-rules/SKILL.md
  t "TC-011 after an update the $d copy has both new rules, once each" has_both_rules "$f"
  t "TC-011 after an update the $d copy keeps the old rules" has_base_rules "$f"
  t "TC-011 the $d copy is replaced, with no .factory-new beside it" test ! -e "$f.factory-new"
done
cp "$U/.agents/skills/factory-testing-rules/SKILL.md" "$WORK/after-first-update.md"
install_into "$ROOT" "$U"
t "TC-011 a second update leaves the same skill" cmp "$WORK/after-first-update.md" "$U/.agents/skills/factory-testing-rules/SKILL.md"

echo "changelog"
# changelog_entry: the release sections of CHANGELOG.md that note the testing-rules skill with both rules, found by
# their text wherever they are, never by being the topmost one.
changelog_entry() {
  awk '/^## / {if (s != "") print s; s = ""} {s = s " " $0} END {if (s != "") print s}' CHANGELOG.md |
    grep -iE 'testing-rules|testing rules' | grep -iE 'independent' | grep -iE 'latest|under test|growing record'
}
t "TC-012 CHANGELOG.md has an entry on the testing-rules skill's independent-tests and not-the-latest rules" \
  test -n "$(changelog_entry)"

# A copy of the factory, a git repository as the delivery checks above need, with the kill-mutants scenario edited
# as a later change would: comments and blank lines, behaviour unchanged. The run of this file in the copy skips
# this section (TESTRULES_NESTED), so it does not copy itself again.
if [ -z "${TESTRULES_NESTED:-}" ]; then
  echo "editing the kill-mutants scenario (#135)"
  C=$WORK/edited; source_copy "$C"; empty_repo "$C"
  sc=$C/evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh
  { head -n 1 "$sc"; printf '\n# A comment a later change adds; what the scenario sets up is unchanged.\n'
    tail -n +2 "$sc"; printf '\n'; } >"$WORK/scenario.sh" && cp "$WORK/scenario.sh" "$sc"
  commit_all "$C" "edit the kill-mutants scenario"
  edited_run_is_green() {
    TESTRULES_NESTED=1 bash "$C/tests/testing-rules.test.sh" >"$WORK/edited.log" 2>&1 ||
      { grep -E '^  FAIL|passed,' "$WORK/edited.log"; return 1; }
    ! grep -E '^  FAIL' "$WORK/edited.log"
  }
  t "#135 TC-003 with the kill-mutants scenario edited in comments and blank lines only, this file passes with no failing check" \
    edited_run_is_green
  # The contrast: an edit that breaks the scenario's setup still fails the setup-only check of TC-008.
  printf '\nsetup() { return 1; }\n' >>"$sc"
  t "#135 TC-003 an edit that breaks the kill-mutants scenario's setup fails the setup-only check" \
    bash -c '! "$1/evals/run.sh" --setup-only skill-testing-rules-kill-mutants' _ "$C"
fi

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
