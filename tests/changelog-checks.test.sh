#!/usr/bin/env bash
# Changelog checks read the section of their own version (#129, FR-CLCHECK-001 to FR-CLCHECK-008): the topmost-section
# guard (tests/changelog-guard.sh) on fixture test folders, the guard on the repository's own tests, #76's check on
# changelogs with newer sections on top, and the offline suite (tests/run.sh) on copies of the repository. Also #217
# (FR-CLCHECK-008, FR-CLCHECK-012): the fragment changelog.d/129.md and what the technical specification says of it;
# #235 (FR-CLCHECK-013): both specifications say release v1.5.0 consumed that fragment.
# Every fixture that holds a topmost read is written with a heredoc, so that the guard does not flag this file. Offline.
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems" | head -40; fi; }

GUARD=$ROOT/tests/changelog-guard.sh
# fx <path> (stdin: its content): a fixture file, its folder created.
fx() { mkdir -p "$(dirname -- "$1")" && cat >"$1"; }
# guard <dir>: the guard run on a tests folder; OUT is its output, ST its exit status.
guard() { OUT=$(bash "$GUARD" "$1" 2>&1); ST=$?; }
# names <file[:line]>: the regex that finds that file (and line) in the guard's output, and no longer line number.
names() { printf '(^|/)%s([^0-9]|$)' "$(sed 's/\./\\./g' <<<"$1")"; }
# refused <dir> <file:line>...: nothing when the guard fails on the folder and names each file:line, else the problems.
refused() {
  local d=$1 n p=""
  shift
  guard "$d"
  [ "$ST" -ne 0 ] || p+="the guard exited 0"$'\n'
  for n in "$@"; do grep -qE -- "$(names "$n")" <<<"$OUT" || p+="the output does not name $n"$'\n'; done
  [ -z "$p" ] || printf '%sits output:\n%s\n' "$p" "$OUT"
}
# passes <dir>: nothing when the guard exits 0 on the folder and prints nothing, else the problems.
passes() {
  guard "$1"
  [ "$ST" -eq 0 ] || echo "the guard exited $ST on $(basename -- "$1")"
  [ -z "$OUT" ] || printf 'it printed:\n%s\n' "$OUT"
}

echo "the guard refuses a topmost read (FR-CLCHECK-004, FR-CLCHECK-005)"
D=$WORK/tc001/tests
fx "$D/top.test.sh" <<'EOF'
#!/usr/bin/env bash
# A changelog check that reads the newest section.
set -uo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
p=""
top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)
grep -qi 'monorepo' <<<"$top" || p="no entry for the monorepo guide"
[ -z "$p" ]
EOF
expect "TC-001 a shell check whose line 7 reads the first section of CHANGELOG.md fails the guard, naming top.test.sh:7" \
  "$(refused "$D" top.test.sh:7)"

# The other forms of a first-section read in a shell check, each on line 3 of its own fixture.
fx "$WORK/tc001-variants.txt" <<'EOF'
top=$(awk '/^## / {n++} n==1' CHANGELOG.md)
top=$(awk '/^## / {count++} count == 1' CHANGELOG.md)
top=$(sed -n '/^## /,/^## /p' CHANGELOG.md)
latest=$(grep -m 1 '^## ' CHANGELOG.md)
latest=$(grep -m1 "^## " CHANGELOG.md)
latest=$(grep '^## ' CHANGELOG.md | head -1)
latest=$(grep '^## ' CHANGELOG.md | head -n 1)
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc001-$i/tests
  mkdir -p "$D"
  printf '#!/usr/bin/env bash\n# A first-section read, variant %s.\n%s\n' "$i" "$line" >"$D/top.test.sh"
  expect "TC-001 the first-section read \`$line\` on line 3 fails the guard, naming top.test.sh:3" "$(refused "$D" top.test.sh:3)"
done <"$WORK/tc001-variants.txt"

D=$WORK/tc002/tests
fx "$D/top.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const top = readFileSync('CHANGELOG.md', 'utf8').split(/^## /m)[1];

test('the newest entry names the monorepo guide', () => {
  assert.match(top, /monorepo/i);
});
EOF
expect "TC-002 a Node check whose line 4 takes the second part of the changelog split on its headings fails the guard, naming top.test.mjs:4" \
  "$(refused "$D" top.test.mjs:4)"

fx "$WORK/tc002-variants.txt" <<'EOF'
const top = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').split(/^## /m).slice(1)[0];
const top = readFileSync('../CHANGELOG.md', 'utf8').split(/^## /m).at(1);
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc002-$i/tests
  mkdir -p "$D"
  printf "import { readFileSync } from 'node:fs';\n// A first-section read, variant %s.\n%s\n" "$i" "$line" >"$D/top.test.mjs"
  expect "TC-002 the first-section read \`$line\` on line 3 fails the guard, naming top.test.mjs:3" "$(refused "$D" top.test.mjs:3)"
done <"$WORK/tc002-variants.txt"

D=$WORK/tc002-sliced/tests
fx "$D/top.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const sections = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').split(/^## /m).slice(1);

test('the newest entry names the monorepo guide', () => {
  assert.match(sections[0], /monorepo/i);
});
EOF
expect "TC-002 sections[0] of the changelog split on its headings, sliced from 1, fails the guard, naming top.test.mjs" \
  "$(refused "$D" top.test.mjs)"

D=$WORK/tc002-unsliced/tests
fx "$D/top.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const sections = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').split(/^## /m);

test('the newest entry names the monorepo guide', () => {
  assert.match(sections[1], /monorepo/i);
});
EOF
expect "TC-002 sections[1] of the changelog split on its headings fails the guard, naming top.test.mjs" \
  "$(refused "$D" top.test.mjs)"

D=$WORK/tc003/tests
fx "$D/a.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)
[ -n "$top" ]
own=$(awk '/^## 1\.3\.0( |$)/ {on = 1; next} /^## / {on = 0} on' CHANGELOG.md)
[ -n "$own" ]
EOF
fx "$D/b.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const own = text.split(/^## /m).find((s) => /^1\.3\.0( |\n)/.test(s));

test('the newest entry', () => {
  const top = readFileSync('../CHANGELOG.md', 'utf8').split(/^## /m)[1];
  assert.ok(top);
  assert.ok(own);
  const first = readFileSync('../CHANGELOG.md', 'utf8').split(/^## /m).slice(1)[0];
  assert.ok(first);
});
EOF
p=$(refused "$D" a.test.sh:3 b.test.mjs:9 b.test.mjs:12)
guard "$D"
n=$(grep -cE '\.test\.(sh|mjs):[0-9]+' <<<"$OUT")
[ "$n" = 3 ] || p+=$'\n'"the output names $n lines, not 3:"$'\n'"$OUT"
expect "TC-003 three topmost reads in two files are each named: a.test.sh:3, b.test.mjs:9 and b.test.mjs:12, and no other line" "$p"
guard "$D"
first=$OUT
guard "$D"
p=""
[ "$OUT" = "$first" ] || p=$(printf 'the second run printed something else:\n%s\n---\n%s\n' "$first" "$OUT")
expect "TC-003 a second run of the guard on the same folder prints the same output" "$p"

echo "the guard passes the reads it must not refuse (FR-CLCHECK-007)"
D=$WORK/tc004/tests
fx "$D/heading.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
own=$(awk '/^## 1\.3\.0( |$)/ {on = 1; next} /^## / {on = 0} on' CHANGELOG.md)
[ -n "$own" ]
also=$(awk '/^## / {on = ($0 == "## 1.3.0" || index($0, "## 1.3.0 ") == 1)} on' CHANGELOG.md)
[ -n "$also" ]
patch=$(awk '/^## 0\.11\.2( |$)/ {on = 1; next} on && /^## / {exit} on' CHANGELOG.md)
[ -n "$patch" ]
heading=$(grep -m 1 '^## 1\.3\.0' CHANGELOG.md)
[ -n "$heading" ]
EOF
fx "$D/heading.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const section = (version) => text.split(/^## /m).slice(1).find((s) => s.startsWith(`${version} `) || s.startsWith(`${version}\n`));

test('the 1.3.0 entry exists', () => {
  assert.ok(section('1.3.0'));
});
EOF
expect "TC-004 checks that select ## 1.3.0 (with or without a date) or ## 0.11.2 (not 0.11.20) by their heading pass the guard silently" \
  "$(passes "$D")"

D=$WORK/tc005/tests
fx "$D/above.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
new=$(awk '/^## 1\.2\.0( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md)
[ -n "$new" ]
EOF
expect "TC-005 a check that reads every section above ## 1.2.0 passes the guard silently" "$(passes "$D")"

D=$WORK/tc006/tests
fx "$D/whole.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
grep -iE 'before hook' CHANGELOG.md | grep -qi duration
EOF
fx "$D/whole.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

test('the changelog mentions the before hook', () => {
  assert.match(readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8'), /before hook[^\n]*duration/i);
});
EOF
expect "TC-006 checks that search the whole changelog, in shell and in Node, pass the guard silently" "$(passes "$D")"

D=$WORK/tc007/tests
fx "$D/fixture.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
WORK=$(mktemp -d)
V9=$WORK/v9
printf '# Changelog\n\n## 2.0.0\n\nNew.\n\n## 1.0.0\n\nOld.\n' >"$WORK/CHANGELOG.md"
top=$(awk '/^## / {n++} n == 1' "$WORK/CHANGELOG.md")
[ -n "$top" ]
mkdir -p "$V9"
printf '# Changelog\n\n## 9.9.9\n\nA release.\n' >"$V9/CHANGELOG.md"
latest=$(grep -m 1 '^## ' $V9/CHANGELOG.md)
first=$(sed -n '/^## /,/^## /p' "${WORK}/CHANGELOG.md")
[ -n "$latest$first" ]
EOF
expect "TC-007 a test that reads the first section of its own temporary CHANGELOG.md (\$WORK, \$V9, \${WORK}) passes the guard silently" \
  "$(passes "$D")"

D=$WORK/tc007-mixed/tests
fx "$D/fixture.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
top=$(awk '/^## / {n++} n == 1' "$WORK/CHANGELOG.md")
[ -n "$top" ]
: 7
: 8
: 9
: 10
: 11
: 12
: 13
: 14
: 15
: 16
: 17
: 18
cd "$ROOT" || exit 1
top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)
[ -n "$top" ]
EOF
p=$(refused "$D" fixture.test.sh:20)
guard "$D"
! grep -qE -- "$(names fixture.test.sh:5)" <<<"$OUT" || p+=$'\n'"the output names the fixture read on line 5:"$'\n'"$OUT"
expect "TC-007 a file with a fixture read on line 5 and a read of the repository's CHANGELOG.md on line 20 is refused naming :20, not :5" "$p"

D=$WORK/tc013-empty/tests
mkdir -p "$D"
expect "TC-013 an empty tests folder passes the guard silently" "$(passes "$D")"
expect "TC-013 an absent tests folder passes the guard silently" "$(passes "$WORK/tc013-absent/tests")"

D=$WORK/tc013-plain/tests
fx "$D/plain.test.sh" <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
[ "$(printf 'a\nb\n' | awk 'NR == 1')" = a ]
EOF
fx "$D/plain.test.mjs" <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert/strict';

test('the first part', () => {
  assert.equal('a## b'.split(/## /)[1], ' b'.trim());
});
EOF
expect "TC-013 tests that never mention the changelog pass the guard silently" "$(passes "$D")"

D=$WORK/tc013-other/tests
fx "$D/helper.sh" <<'EOF'
#!/usr/bin/env bash
top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)
echo "$top"
EOF
fx "$D/notes.md" <<'EOF'
Do not write `awk '/^## / {n++} n == 1' CHANGELOG.md` in a test.
EOF
fx "$D/fixtures/old.test.sh" <<'EOF'
#!/usr/bin/env bash
top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)
echo "$top"
EOF
expect "TC-013 a topmost read in helper.sh, notes.md or a subfolder (not *.test.sh or *.test.mjs of the folder) is ignored" \
  "$(passes "$D")"

echo "the repository's changelog checks (FR-CLCHECK-001, FR-CLCHECK-002, FR-CLCHECK-006)"
expect "TC-008 the guard on the repository's own tests/ exits 0 and prints nothing, this file included" "$(passes "$ROOT/tests")"
OUT=$(bash "$GUARD" 2>&1)
ST=$?
p=""
[ "$ST" -eq 0 ] || p+="the guard exited $ST"$'\n'
[ -z "$OUT" ] || p+="it printed:"$'\n'"$OUT"
expect "TC-008 the guard without an argument scans the repository's tests/, exits 0 and prints nothing" "$p"

# #76's check: changelog_section of tests/static.test.sh, as it is defined there, and the grep of the check.
eval "$(awk '/^changelog_section\(\)/ {on = 1} on {print} on && /^}/ {exit}' "$ROOT/tests/static.test.sh")"
declare -F changelog_section >/dev/null || changelog_section() { echo "tests/static.test.sh defines no changelog_section"; }
check76() { changelog_section "$1" 0.11.2 | grep -F -e 'MONOREPOS.md' | grep -qF -e 'factory setup'; }
# on_top <changelog> <heading> <text> (stdout: the changelog with that section on top of its first release section).
on_top() {
  awk -v h="$2" -v t="$3" '!done && /^## / {print h; print ""; print t; print ""; done = 1} {print}' "$1"
}
REAL=$WORK/changelog-real.md
cp "$ROOT/CHANGELOG.md" "$REAL"
on_top "$REAL" '## 0.12.0 — 2099-01-01' 'Nothing else.' >"$WORK/cl-0.12.0.md"
on_top "$REAL" '## 99.0.0 — 2099-01-01' 'Nothing else.' >"$WORK/cl-99.md"
on_top "$WORK/cl-99.md" '## 99.1.0 — 2099-02-01' 'Nothing either.' >"$WORK/cl-99-twice.md"

p=""
grep -qF 'changelog_section CHANGELOG.md 0.11.2' "$ROOT/tests/static.test.sh" ||
  p+="tests/static.test.sh has no changelog_section read of 0.11.2"$'\n'
! grep -qE "\{ *[A-Za-z_]+\+\+ *\} *[A-Za-z_]+ *== *1" "$ROOT/tests/static.test.sh" ||
  p+="tests/static.test.sh still holds a first-section awk counter"$'\n'
expect "TC-009 #76's check in tests/static.test.sh reads changelog_section 0.11.2, not a first section" "$p"
p=""
check76 "$WORK/cl-0.12.0.md" || p+="#76's check fails with ## 0.12.0 on top"$'\n'
head -n 1 <<<"$(changelog_section "$WORK/cl-0.12.0.md" 0.11.2)" | grep -qE '^## 0\.11\.2( |$)' ||
  p+="the section read is not headed ## 0.11.2: $(changelog_section "$WORK/cl-0.12.0.md" 0.11.2 | head -n 1)"$'\n'
expect "TC-009 with ## 0.12.0 on top of CHANGELOG.md, #76's check passes and reads the section headed ## 0.11.2" "$p"
p=""
check76 "$WORK/cl-99-twice.md" || p="#76's check fails with two sections on top"
expect "TC-009 with two new sections on top, #76's check still passes" "$p"
awk '/^## / {skip = ($0 ~ /^## 0\.11\.2( |$)/)} !skip' "$REAL" >"$WORK/cl-no-0.11.2.md"
p=""
! check76 "$WORK/cl-no-0.11.2.md" || p="#76's check passes on a changelog without ## 0.11.2"
expect "TC-009 without a ## 0.11.2 section, #76's check fails" "$p"
awk '/^## / {on = ($0 ~ /^## 0\.11\.2( |$)/)} !(on && /MONOREPOS\.md/)' "$REAL" >"$WORK/cl-no-line.md"
p=""
! check76 "$WORK/cl-no-line.md" || p="#76's check passes on a ## 0.11.2 section without the MONOREPOS.md line"
expect "TC-009 a ## 0.11.2 section without the MONOREPOS.md line fails #76's check" "$p"
on_top "$WORK/cl-no-line.md" '## 0.11.20 — 2099-01-01' '- MONOREPOS.md now tells that factory setup runs it (0.11.20 marker).' \
  >"$WORK/cl-0.11.20.md"
p=""
! check76 "$WORK/cl-0.11.20.md" || p+="#76's check passes on the MONOREPOS.md line of ## 0.11.20"$'\n'
! changelog_section "$WORK/cl-0.11.20.md" 0.11.2 | grep -qF '0.11.20 marker' || p+="the 0.11.2 section read holds the text of ## 0.11.20"$'\n'
expect "TC-009 a ## 0.11.20 section on top is not read as ## 0.11.2" "$p"

echo "every changelog check names its version (FR-CLCHECK-001)"
p=""
while read -r file versions; do
  for v in ${versions//,/ }; do
    grep -E 'CHANGELOG\.md' "$ROOT/tests/$file" | grep -qE -- "$(sed 's/\./\\\\?\\./g' <<<"$v")" ||
      p+="tests/$file has no changelog read naming $v"$'\n'
  done
done <<'EOF'
static.test.sh 0.11.0,0.11.2,1.0.0,1.2.0
supervisor-priority.test.sh 0.11.2
ai-requests.test.sh 0.15.1,1.2.0,1.2.4
launch-without-label.test.sh 0.16.0
log-groups.test.sh 0.9.0
progress-comment.test.sh 0.11.0
run-summary.test.sh 0.15.0
priority-migration-docs.test.sh 1.2.5
EOF
expect "TC-014 each existing changelog check still names its version in its changelog read" "$p"
p=""
grep -qF 'changelog_section "$1" 0.10.0' "$ROOT/tests/static.test.sh" ||
  p+="static.test.sh's folder_rules_entry_problem (TC-026) does not read changelog_section 0.10.0"$'\n'
D=$WORK/tc014/tests
mkdir -p "$D"
cp "$ROOT/tests/static.test.sh" "$ROOT/tests/testing-rules.test.sh" "$D/"
p+=$(passes "$D")
expect "TC-014 static.test.sh's TC-026 reads 0.10.0 and testing-rules.test.sh's changelog_entry reads the whole file: the guard passes both" "$p"
p=""
for f in "$ROOT"/tests/*.test.sh "$ROOT"/tests/*.test.mjs; do
  [ "$(basename -- "$f")" != changelog-checks.test.sh ] || continue
  grep -nE "\{ *[A-Za-z_]+\+\+ *\} *[A-Za-z_]+ *== *1" "$f" | sed "s|^|tests/$(basename -- "$f"):|"
done >"$WORK/counters.txt"
[ ! -s "$WORK/counters.txt" ] || p=$(printf 'a first-section awk is left:\n'; cat "$WORK/counters.txt")
expect "TC-014 no test file outside this one holds a first-section awk counter" "$p"

echo "the changelog entry (FR-CLCHECK-008)"
# A change's entry is its fragment changelog.d/<issue>.md until the daily release moves it into CHANGELOG.md, so both
# are read together: each release section of CHANGELOG.md and each fragment is one entry.
files=("$ROOT/CHANGELOG.md")
for f in "$ROOT"/changelog.d/*.md; do [ ! -f "$f" ] || [ "$(basename -- "$f")" = README.md ] || files+=("$f"); done
entry=$(awk 'FNR == 1 || /^## / {if (s != "") print s; s = $0; next} {s = s " " $0} END {if (s != "") print s}' "${files[@]}" |
  grep -iE 'changelog check' | grep -iF 'topmost' | grep -iF 'own version')
p=""
[ -n "$entry" ] || p="no release section of CHANGELOG.md nor fragment of changelog.d/ mentions changelog checks with \"topmost\" and \"own version\""
expect "TC-012 a release section of CHANGELOG.md or a fragment of changelog.d/ says changelog checks read their own version's section and the offline tests refuse a topmost read" "$p"

echo "the fragment of #129 and the technical specification (#217, FR-CLCHECK-008, FR-CLCHECK-012)"
# The TC numbers of this block are those of docs/changes/2026-12-25-0217-*/testcases.md, not the #129 ones above.
# cases217 <root>: the #217 cases on the repository at <root> (its fragment, specifications, RELEASING.md and
# tools/release.sh). #235's TC-008 runs it again on copies, with the fragment gone and recreated.
cases217() {
  local root=$1 p="" changes out changed n f place text line lines
  local FRAG=$root/changelog.d/129.md
  local TECH=$root/docs/specifications/changelog-checks/technical.md
  local FUNC=$root/docs/specifications/changelog-checks/functional.md
  local RELEASING=$root/docs/RELEASING.md
  local tier_row doc_section files_rows ts_rows
  # The daily release turns the fragment into a release section of CHANGELOG.md and deletes it, so once it is gone the
  # entry is looked for in any release section (a whole-file search, never the topmost section).
  if [ ! -f "$FRAG" ]; then
    awk '/^## [0-9]+\.[0-9]+\.[0-9]+/ {on = 1; next} /^## / {on = 0} on && /^- /' "$root/CHANGELOG.md" |
      grep -F 'own version' | grep -qF 'topmost' ||
      p="changelog.d/129.md does not exist and no '- ' entry of a release section of CHANGELOG.md names 'own version' and 'topmost'"
  else
    [ "$(head -n 1 "$FRAG")" = "Step: patch" ] || p+="its first line is not 'Step: patch': $(head -n 1 "$FRAG")"$'\n'
    grep -qx '### Changes' "$FRAG" || p+="it has no ### Changes heading"$'\n'
    changes=$(awk '/^### / {on = ($0 == "### Changes"); next} on' "$FRAG")
    grep -E '^- ' <<<"$changes" | grep -F 'own version' | grep -qF 'topmost' ||
      p+="no '- ' entry under ### Changes names 'own version' and 'topmost'"$'\n'
    out=$(bash "$root/tools/release.sh" check "$FRAG" 2>&1) || p+="tools/release.sh check failed:"$'\n'"$out"$'\n'
  fi
  expect "TC-001 (#217) changelog.d/129.md starts with Step: patch, has a ### Changes entry naming own version and topmost, and passes tools/release.sh check, or the release entry made from it names own version and topmost" "$p"

  if git -C "$root" rev-parse --verify -q main >/dev/null 2>&1; then
    changed=$(git -C "$root" diff --name-only main...HEAD 2>&1)
    p=$(grep -xE 'CHANGELOG\.md|core/VERSION' <<<"$changed" | sed 's/^/the change edits /')
    expect "TC-002 (#217) the change edits neither CHANGELOG.md nor core/VERSION (git diff main...HEAD)" "$p"
  else
    ok "TC-002 (#217) skipped: the branch main is not available (shallow clone)"
  fi

  p=""
  grep -qF 'changelog.d/<issue>.md' "$RELEASING" || p+="docs/RELEASING.md does not name the fragments changelog.d/<issue>.md"$'\n'
  grep -qF 'never touches `core/VERSION` or `CHANGELOG.md`' "$RELEASING" ||
    p+="docs/RELEASING.md does not say a change never touches core/VERSION or CHANGELOG.md"$'\n'
  grep -F 'tools/release.sh apply' "$RELEASING" | grep -F 'CHANGELOG.md' | grep -qF 'core/VERSION' ||
    p+="docs/RELEASING.md does not say the daily release writes the CHANGELOG.md entry and sets core/VERSION"$'\n'
  [ ! -f "$FRAG" ] || [ "$(head -n 1 "$FRAG")" = "Step: patch" ] ||
    p+="the step line of changelog.d/129.md is not 'Step: patch'"$'\n'
  n=0
  for f in "$root"/changelog.d/*; do [ "$(basename -- "$f")" != 129.md ] || n=$((n + 1)); done
  [ "$n" -le 1 ] || p+="changelog.d/ holds $n files named 129.md, not at most 1"$'\n'
  expect "TC-003 (#217) docs/RELEASING.md leaves the entry and the version to the daily release, and the fragment's step, while it exists, is patch" "$p"

  p=$(grep -nF '1.3.2' "$TECH")
  expect "TC-004 (#217) technical.md of changelog-checks holds no 1.3.2" "$p"

  # The four places of technical.md that state the change's changelog work.
  tier_row=$(grep -E '^\| Documentation \|' "$TECH")
  doc_section=$(awk '/^### Documentation *$/ {on = 1; next} on && /^#/ {exit} on && NF' "$TECH")
  files_rows=$(awk '/^## Files to change *$/ {on = 1; next} on && /^#/ {exit} on && /^\|/' "$TECH" | grep -vE '^\| *(File|-+) *\|')
  ts_rows=$(grep -E '^\| TS-CLCHECK-[0-9]+ \|' "$TECH" | awk -F'|' '$3 ~ /FR-CLCHECK-008/')
  p=""
  for place in tier_row doc_section files_rows ts_rows; do
    text=${!place}
    [ -n "$text" ] || { p+="$place: nothing extracted"$'\n'; continue; }
    grep -qF 'changelog.d/129.md' <<<"$text" || p+="$place does not name changelog.d/129.md:"$'\n'"$text"$'\n'
  done
  n=$(grep -c . <<<"$ts_rows")
  [ -z "$ts_rows" ] || [ "$n" = 1 ] || p+="$n TS- rows realise FR-CLCHECK-008, not 1"$'\n'
  expect "TC-005 (#217) the Documentation tier row and section, the Files to change rows and the FR-CLCHECK-008 TS row of technical.md name changelog.d/129.md" "$p"

  # A line that tells where release v1.5.0 consumed the fragment (#235) names CHANGELOG.md as the release's work, not
  # the change's: "consumed" counts as leaving it to the release.
  p=""
  lines=$(printf '%s\n' "$tier_row" "$doc_section" "$files_rows" "$ts_rows" | grep -E 'core/VERSION|CHANGELOG\.md')
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    grep -qiE 'unchanged|leaves|does not|consumed' <<<"$line" ||
      p+="a line names CHANGELOG.md or core/VERSION without saying it stays unchanged: $line"$'\n'
    ! grep -qiE 'bump|new section|entry and version' <<<"$line" || p+="a line makes the change edit CHANGELOG.md or core/VERSION: $line"$'\n'
  done <<<"$lines"
  ! awk -F'|' '{f = $2; gsub(/[ `]/, "", f)} f == "CHANGELOG.md" || f == "core/VERSION"' <<<"$files_rows" | grep -q . ||
    p+="the Files to change table has a row for CHANGELOG.md or core/VERSION"$'\n'
  expect "TC-006 (#217) where technical.md names CHANGELOG.md or core/VERSION as changelog work, it says the change leaves them unchanged" "$p"

  p=""
  grep -qF 'changelog.d/129.md' "$TECH" || p+="technical.md does not name changelog.d/129.md"$'\n'
  grep -qF 'changelog.d/129.md' "$FUNC" || p+="functional.md does not name changelog.d/129.md"$'\n'
  for f in "$TECH" "$FUNC"; do
    grep -nF 'core/VERSION' "$f" | grep -viE 'unchanged|untouched|neither|leaves|does not|no `core/VERSION`' |
      sed "s|^|$(basename -- "$f"):|; s|$| (names core/VERSION without leaving it unchanged)|"
    grep -nE '^## [0-9]' "$f" | sed "s|^|$(basename -- "$f"):|; s|$| (a release section written by hand)|"
  done >"$WORK/tc007-217.txt"
  [ ! -s "$WORK/tc007-217.txt" ] || p+=$(cat "$WORK/tc007-217.txt")$'\n'
  grep -qF 'never touches `core/VERSION` or `CHANGELOG.md`' "$RELEASING" ||
    p+="docs/RELEASING.md does not tell that a change never touches core/VERSION or CHANGELOG.md"$'\n'
  expect "TC-007 (#217) technical.md and functional.md name changelog.d/129.md, and none of them nor RELEASING.md makes this change edit CHANGELOG.md or core/VERSION" "$p"
}
FAILS_BEFORE_217=$FAILS
cases217 "$ROOT"
FAILS_217=$((FAILS - FAILS_BEFORE_217))

echo "#235: the specifications say release v1.5.0 consumed changelog.d/129.md (FR-CLCHECK-008, FR-CLCHECK-013)"
# The TC numbers of this block are those of docs/changes/2026-12-27-0859-issue-235-*/testcases.md.
FRAG=$ROOT/changelog.d/129.md
TECH=$ROOT/docs/specifications/changelog-checks/technical.md
FUNC=$ROOT/docs/specifications/changelog-checks/functional.md

req008=$(grep -F -- '- **FR-CLCHECK-008**:' "$FUNC")
crit129=$(grep -F -- '- `changelog.d/129.md`' "$FUNC")
p=""
for v in req008 crit129; do
  n=$(grep -c . <<<"${!v}")
  [ "$n" = 1 ] || p+="$v: $n lines extracted from functional.md, not 1"$'\n'
done
for s in 'release v1.5.0' 'not recreated'; do
  grep -qF -- "$s" <<<"$req008" || p+="the FR-CLCHECK-008 line does not say \"$s\""$'\n'
done
for s in 'holds the entry until the daily release turns it into a' '(1.5.0)' 'adds no' 'core/VERSION'; do
  grep -qF -- "$s" <<<"$crit129" || p+="the changelog.d/129.md acceptance criterion does not say \"$s\""$'\n'
done
printf '%s\n' "$req008" "$crit129" | grep -E 'exists with|129\.md` exists|must exist|exists now' |
  sed 's/^/a line says the fragment exists now: /' >"$WORK/tc001-235.txt"
[ ! -s "$WORK/tc001-235.txt" ] || p+=$(cat "$WORK/tc001-235.txt")$'\n'
expect "#235 TC-001 functional.md's FR-CLCHECK-008 says release v1.5.0 consumed the fragment, not recreated, and its acceptance criterion says it holds the entry until the daily release (1.5.0)" "$p"

# stale <functional.md> <technical.md>: nothing when no line of either file says changelog.d/129.md exists now, asks for
# it, or presents its release.sh check as passing or run now; else the lines. FR-CLCHECK-013 states that rule in the
# negative ("nor asks for it to be created"), so its own line is not read as a request.
stale() {
  local f
  for f in "$@"; do
    grep -nF 'changelog.d/129.md' "$f" | grep -vF -- '- **FR-CLCHECK-013**:' | grep -E 'to be created|must exist|exists with' |
      sed "s|^|$(basename -- "$f"):| ; s|$| (asks for the fragment or says it exists)|"
    grep -nF 'release.sh check changelog.d/129.md' "$f" | grep -vE 'only while|consumed' |
      sed "s|^|$(basename -- "$f"):| ; s|$| (the check without only while or consumed)|"
    grep -nF 'release.sh check changelog.d/129.md' "$f" | grep -E 'passes\.[[:space:]]*$' |
      sed "s|^|$(basename -- "$f"):| ; s|$| (the check passes now)|"
    grep -nF 'release.sh check changelog.d/129.md' "$f" | grep -F 'is run' | grep -vF 'only while' |
      sed "s|^|$(basename -- "$f"):| ; s|$| (the check is run now)|"
  done
}
expect "#235 TC-002 no line of functional.md or technical.md says changelog.d/129.md exists, asks for it, or runs its release.sh check now" \
  "$(stale "$FUNC" "$TECH")"

# restore <file> <prefix> <line> <copy>: <copy> is <file> with the lines that start with <prefix> replaced by <line>.
restore() { awk -v pre="$2" -v new="$3" 'index($0, pre) == 1 {print new; next} {print}' "$1" >"$4"; }
D=$WORK/tc002-235
mkdir -p "$D"
OLD_CRIT='- `changelog.d/129.md` exists with the entry; the change adds no `CHANGELOG.md` section and does not modify `core/VERSION`.'
OLD_DOC='- `changelog.d/129.md`: first line `Step: patch`, then a `### Changes` entry: changelog checks read the section of their own version, and the offline tests (`tests/changelog-guard.sh`, run by `tests/run.sh`) refuse a check that reads the topmost section, naming file and line. The entry contains the words `topmost` and `own version`. `bash tools/release.sh check changelog.d/129.md` passes.'
OLD_ROW='| TC-001, TC-003 | read `changelog.d/129.md` and `docs/RELEASING.md`; run `bash tools/release.sh check changelog.d/129.md` |'
restore "$FUNC" '- `changelog.d/129.md`' "$OLD_CRIT" "$D/functional-crit.md"
restore "$TECH" '- `changelog.d/129.md`:' "$OLD_DOC" "$D/technical-doc.md"
restore "$TECH" '| TC-001, TC-003 |' "$OLD_ROW" "$D/technical-row.md"
p=""
grep -qxF -- "$OLD_CRIT" "$D/functional-crit.md" || p+="the fixture functional-crit.md does not hold the old criterion"$'\n'
grep -qxF -- "$OLD_DOC" "$D/technical-doc.md" || p+="the fixture technical-doc.md does not hold the old Documentation line"$'\n'
grep -qxF -- "$OLD_ROW" "$D/technical-row.md" || p+="the fixture technical-row.md does not hold the old #217 table row"$'\n'
[ -n "$(stale "$D/functional-crit.md" "$TECH")" ] || p+="the check passes with the old acceptance criterion restored"$'\n'
[ -n "$(stale "$FUNC" "$D/technical-doc.md")" ] || p+="the check passes with the old Documentation line restored"$'\n'
[ -n "$(stale "$FUNC" "$D/technical-row.md")" ] || p+="the check passes with the old #217 table row restored"$'\n'
expect "#235 TC-002 with a pre-change line restored (the 'exists with' criterion, the 'passes.' sentence, the 'run' table row), the check fails" "$p"

# The #217 test table: the rows under "## Documentation fix of #217", up to the next heading.
table217=$(awk '/^## Documentation fix of #217/ {on = 1; next} on && /^#/ {exit} on && /^\|/' "$TECH")
consumed=$(T217=$table217 awk 'BEGIN {n = split(ENVIRON["T217"], r, "\n"); for (i = 1; i <= n; i++) row[r[i]] = 1}
  /^### Documentation *$/ {doc = 1} /^## Files to change *$/ {doc = 0}
  index($0, "v1.5.0") && index($0, "consumed") && !($0 in row) {print (doc ? "in" : "out") "\t" $0}' "$TECH")
p=""
n=$(grep -c . <<<"$consumed")
[ "$n" = 1 ] || p+="$n lines of technical.md outside the #217 table name v1.5.0 and consumed, not 1:"$'\n'"$consumed"$'\n'
for s in 'only while the fragment exists' 'release.sh check changelog.d/129.md'; do
  grep -qF -- "$s" <<<"$consumed" || p+="the v1.5.0 sentence does not say \"$s\""$'\n'
done
[ -z "$consumed" ] || ! grep -qv $'^in\t' <<<"$consumed" || p+="the v1.5.0 sentence is not in the Documentation section"$'\n'
expect "#235 TC-003 technical.md holds exactly one sentence, in its Documentation section, that v1.5.0 consumed the fragment and its check runs only while the fragment exists" "$p"

row=$(grep -F -- '| TC-001, TC-003 |' <<<"$table217")
p=""
[ -n "$row" ] || p+="no | TC-001, TC-003 | row under ## Documentation fix of #217"$'\n'
for s in 'changelog.d/129.md' 'release.sh check' 'only while'; do
  [ -z "$row" ] || grep -qF -- "$s" <<<"$row" || p+="the TC-001, TC-003 row does not say \"$s\": $row"$'\n'
done
row002=$(grep -F -- '| TC-002 |' <<<"$table217")
grep -F 'CHANGELOG.md' <<<"$row002" | grep -F 'core/VERSION' | grep -qF 'neither' ||
  p+="the TC-002 row does not say the change edits neither CHANGELOG.md nor core/VERSION: $row002"$'\n'
ts005=$(grep -F -- '| TS-CLCHECK-005 |' "$TECH")
grep -F 'CHANGELOG.md' <<<"$ts005" | grep -F 'core/VERSION' | grep -qF 'unchanged' ||
  p+="the TS-CLCHECK-005 row does not say the change leaves CHANGELOG.md and core/VERSION unchanged: $ts005"$'\n'
expect "#235 TC-004 the TC-001, TC-003 row of the #217 test table runs release.sh check on changelog.d/129.md only while it exists" "$p"

p=$(grep -nF '1.3.2' "$TECH")
expect "#235 TC-005 technical.md still contains no 1.3.2" "$p"

tier_row=$(grep -E '^\| Documentation \|' "$TECH")
doc_section=$(awk '/^### Documentation *$/ {on = 1; next} on && /^#/ {exit} on && NF' "$TECH")
files_rows=$(awk '/^## Files to change *$/ {on = 1; next} on && /^#/ {exit} on && /^\|/' "$TECH" | grep -vE '^\| *(File|-+) *\|')
ts_rows=$(grep -E '^\| TS-CLCHECK-[0-9]+ \|' "$TECH" | awk -F'|' '$3 ~ /FR-CLCHECK-008/')
p=""
for place in tier_row doc_section files_rows ts_rows; do
  text=${!place}
  [ -n "$text" ] || { p+="$place: nothing extracted"$'\n'; continue; }
  grep -qF 'changelog.d/129.md' <<<"$text" || p+="$place does not name changelog.d/129.md"$'\n'
  ! grep -qiF 'bump' <<<"$text" || p+="$place mentions a bump: $text"$'\n'
  ! grep -qF '## 1.3.2' <<<"$text" || p+="$place mentions ## 1.3.2: $text"$'\n'
  ! grep -qiE '(edit|update|add (an? |the )?(entry|section) to|write (an? |the )?(entry|section) (in|to)) `?(CHANGELOG\.md|core/VERSION)' <<<"$text" ||
    p+="$place asks to edit CHANGELOG.md or core/VERSION: $text"$'\n'
done
n=$(grep -c . <<<"$ts_rows")
[ "$n" = 1 ] || p+="$n TS- rows realise FR-CLCHECK-008, not 1"$'\n'
expect "#235 TC-006 the tier row, the Documentation section, the Files to change rows and the FR-CLCHECK-008 TS row still name changelog.d/129.md, with no bump, ## 1.3.2 or edit of CHANGELOG.md or core/VERSION" "$p"

entries() { awk '/^- / && index($0, "own version") && index($0, "topmost")' "$@"; }
files=("$ROOT/CHANGELOG.md")
for f in "$ROOT"/changelog.d/*.md; do [ ! -f "$f" ] || [ "$(basename -- "$f")" = README.md ] || files+=("$f"); done
p=""
n=$(grep -cE '^## 1\.5\.0( |$)' "$ROOT/CHANGELOG.md")
[ "$n" = 1 ] || p+="CHANGELOG.md has $n headings ## 1.5.0, not 1"$'\n'
[ -n "$(entries "$ROOT/CHANGELOG.md")" ] || p+="no '- ' entry of CHANGELOG.md names own version and topmost"$'\n'
[ ! -e "$FRAG" ] || p+="changelog.d/129.md exists"$'\n'
n=$(entries "${files[@]}" | grep -c .)
[ "$n" = 1 ] || p+="CHANGELOG.md and changelog.d/*.md hold $n entries naming own version and topmost, not 1"$'\n'
expect "#235 TC-007 CHANGELOG.md has one ## 1.5.0 section and one entry naming own version and topmost, and changelog.d/129.md is absent" "$p"

# TC-008: the #217 cases of this run passed on the repository without the fragment; on copies they take the
# consumed-fragment branch while the fragment is gone, and the fragment branch, still passing, once it is recreated.
p=""
[ "$FAILS_217" -eq 0 ] || p+="$FAILS_217 #217 cases failed in this run on the repository"$'\n'
# copy217 <dir>: what the #217 cases read, copied; tools/release.sh records each call in <dir>/release-calls, then runs.
copy217() {
  mkdir -p "$1/docs/specifications/changelog-checks" "$1/tools"
  cp "$ROOT/CHANGELOG.md" "$1/"
  cp -R "$ROOT/changelog.d" "$1/"
  cp "$TECH" "$FUNC" "$1/docs/specifications/changelog-checks/"
  cp "$ROOT/docs/RELEASING.md" "$1/docs/"
  printf '#!/usr/bin/env bash\necho "$*" >>%q\nexec bash %q "$@"\n' "$1/release-calls" "$ROOT/tools/release.sh" >"$1/tools/release.sh"
}
C=$WORK/tc008-235-gone
copy217 "$C"
rm -f "$C/changelog.d/129.md"
out=$(cases217 "$C")
! grep -q FAIL <<<"$out" || p+="without the fragment, a #217 case fails on a copy:"$'\n'"$out"$'\n'
[ ! -e "$C/release-calls" ] || p+="without the fragment, tools/release.sh ran: $(cat "$C/release-calls")"$'\n'
expect "#235 TC-008 without changelog.d/129.md, the #217 cases pass and do not run tools/release.sh check" "$p"
C=$WORK/tc008-235-back
copy217 "$C"
fx "$C/changelog.d/129.md" <<'EOF'
Step: patch

### Changes

- Changelog checks read the section of their own version; the offline tests refuse a check that reads the topmost section.
EOF
out=$(cases217 "$C")
p=""
! grep -q FAIL <<<"$out" || p+="with the fragment recreated, a #217 case fails on a copy:"$'\n'"$out"$'\n'
grep -qF 'check' "$C/release-calls" 2>/dev/null || p+="with the fragment recreated, tools/release.sh check did not run"$'\n'
expect "#235 TC-008 with changelog.d/129.md recreated in a copy, the #217 cases take the fragment branch and still pass" "$p"

if git -C "$ROOT" rev-parse --verify -q main >/dev/null 2>&1; then
  changed=$(git -C "$ROOT" diff --name-only main...HEAD 2>&1)
  p=$(grep -xE 'CHANGELOG\.md|core/VERSION|changelog\.d/129\.md' <<<"$changed" | sed 's/^/the change edits /')
  expect "#235 TC-009 the change edits neither CHANGELOG.md, core/VERSION nor changelog.d/129.md (git diff main...HEAD)" "$p"
else
  ok "#235 TC-009 skipped: the branch main is not available (shallow clone)"
fi

echo "the offline suite on a copy of the repository (FR-CLCHECK-003, FR-CLCHECK-004)"
# repo_copy <dir> [small|changelog]: the tracked and new files of the factory, as a release ships them (no .git, no evaluation
# results, no placeholder device of a sandbox), committed on main of a new repository, since some tests list its files
# with git. A small copy holds no test file of the repository but one placeholder that passes per step (shell and
# node): its tests/run.sh takes seconds, and only its guard steps can fail it. In a changelog copy the test files that
# do not name the changelog are placeholders too, under their own names, since documents link to them: a new release
# section can break none of them, and the outer suite runs them all already.
# shellcheck disable=SC2059 # the placeholders are formats without arguments
repo_copy() {
  local f
  mkdir -p "$1"
  git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do
      [ -f "$ROOT/$f" ] || continue
      [ "${2:-}" != small ] || case $f in tests/*.test.sh | tests/*.test.mjs) continue ;; esac
      printf '%s\0' "$f"
    done |
    tar -C "$ROOT" --null -T - -cf - | tar -C "$1" -xf -
  local sh='#!/usr/bin/env bash\necho "  ok   a placeholder"\n'
  local mjs="import { test } from 'node:test';\ntest('a placeholder', () => {});\n"
  case ${2:-} in
    small) printf "$sh" >"$1/tests/zz-ok.test.sh"; printf "$mjs" >"$1/tests/zz-ok.test.mjs" ;;
    changelog)
      for f in "$1"/tests/*.test.sh "$1"/tests/*.test.mjs; do
        grep -qiF changelog "$f" && continue
        case $f in *.sh) printf "$sh" >"$f" ;; *) printf "$mjs" >"$f" ;; esac
      done ;;
  esac
}
commit_copy() {
  git -C "$1" init -q -b main 2>/dev/null || { git -C "$1" init -q && git -C "$1" checkout -q -b main; }
  git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@example.com commit -q -m "$2"
}
# suite <copy> <log>: tests/run.sh of the copy, nested (it does not run this file again); its status. The outer suite
# lints already, so the lint step of the copy runs true instead (SHELLCHECK=true).
suite() { FACTORY_NESTED_RUN=1 SHELLCHECK=true bash "$1/tests/run.sh" </dev/null >"$2" 2>&1; }
# failures <log>: the failing lines of a run, for the report: failed tests first, then other error lines.
failures() {
  {
    grep -nE 'FAIL|not ok|^# fail [1-9]|^ *[0-9]+ passed, [1-9]' "$1"
    grep -nE 'error|syntax' "$1" | grep -vE 'FAIL|not ok|^[0-9]+: *(ok |✔)'
  } | head -40
}
# guard_section <log>: what the run printed under "== changelog guard", up to the next "== " line.
guard_section() { awk '/^== / {on = ($0 == "== changelog guard"); next} on' "$1"; }

# One copy per release state, their suites side by side: each copy is its own repository and shares nothing.
C1=$WORK/release-1 C2=$WORK/release-2
repo_copy "$C1" changelog
on_top "$C1/CHANGELOG.md" '## 99.0.0 — 2099-01-01' 'Nothing else.' >"$WORK/cl.md" && mv "$WORK/cl.md" "$C1/CHANGELOG.md"
commit_copy "$C1" "release 99.0.0"
cp -R "$C1" "$C2"
on_top "$C2/CHANGELOG.md" '## 99.1.0 — 2099-02-01' 'Nothing either.' >"$WORK/cl.md" && mv "$WORK/cl.md" "$C2/CHANGELOG.md"
commit_copy "$C2" "release 99.1.0"
suite "$C1" "$WORK/release-1.log" & pid1=$!
suite "$C2" "$WORK/release-2.log" & pid2=$!
wait "$pid1"; st1=$?
wait "$pid2"; st2=$?
# release_suite <status> <log>: nothing when the run passed and the changelog checks ran in it, else the problems.
release_suite() {
  [ "$1" -eq 0 ] || { printf 'tests/run.sh exited %s:\n' "$1"; failures "$2"; }
  grep -qx '== tests/static.test.sh' "$2" || echo "the copy did not run tests/static.test.sh"
}
expect "TC-010 with a new section ## 99.0.0 on top of CHANGELOG.md and no test edited, tests/run.sh exits 0" "$(release_suite "$st1" "$WORK/release-1.log")"
expect "TC-010 with a second section ## 99.1.0 on top as well, tests/run.sh still exits 0" "$(release_suite "$st2" "$WORK/release-2.log")"

# A small copy: the guard step of tests/run.sh is what TC-011 proves, not the other test files.
C=$WORK/topmost
repo_copy "$C" small
fx "$C/tests/zz-topmost.test.sh" <<'EOF'
#!/usr/bin/env bash
# A changelog check that reads the newest section.
set -uo pipefail
cd "$(dirname -- "$0")/.." || exit 1
top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)
[ -n "$top" ]
EOF
commit_copy "$C" "a topmost read"
suite "$C" "$WORK/topmost-1.log"
st=$?
p=""
[ "$st" -ne 0 ] || p+="tests/run.sh exited 0"$'\n'
grep -qE -- "$(names zz-topmost.test.sh:5)" "$WORK/topmost-1.log" || p+="its output does not name zz-topmost.test.sh:5"$'\n'
grep -qx '== supervisor' "$WORK/topmost-1.log" || p+="the other tests did not all run (no == supervisor line)"$'\n'
[ -z "$p" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/topmost-1.log")
expect "TC-011 a new tests/zz-topmost.test.sh, named nowhere in run.sh, whose line 5 reads the first section: tests/run.sh fails naming zz-topmost.test.sh:5" "$p"
fx "$C/tests/zz-topmost.test.sh" <<'EOF'
#!/usr/bin/env bash
# A changelog check that reads the section of its own version.
set -uo pipefail
cd "$(dirname -- "$0")/.." || exit 1
top=$(awk '/^## 0\.11\.2( |$)/ {on = 1; next} /^## / {on = 0} on' CHANGELOG.md)
[ -n "$top" ]
EOF
commit_copy "$C" "the read of its own version"
suite "$C" "$WORK/topmost-2.log"
st=$?
p=""
grep -qx '== changelog guard' "$WORK/topmost-2.log" || p+="tests/run.sh did not run the guard (no == changelog guard line)"$'\n'
[ -z "$(guard_section "$WORK/topmost-2.log")" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/topmost-2.log")$'\n'
[ "$st" -eq 0 ] || p+=$(printf 'tests/run.sh exited %s:\n' "$st"; failures "$WORK/topmost-2.log")
expect "TC-011 once line 5 reads ## 0.11.2 by its heading, the guard prints nothing and tests/run.sh exits 0" "$p"

echo "#230: a changelog check passes wherever its text sits (FR-CLCHECK-009 to FR-CLCHECK-011)"
# The sentences the checks look for and the names of the checks, as literals.
S24='A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`.'
S29='After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two.'
SB='A conflict in a locked test file where the change and the base branch only added lines is resolved by keeping both sides, instead of stopping the run.'
SR="The supervisor retries a factory run cut by its job's time limit like a crash, instead of leaving the queue stuck; a run cancelled by hand says so in the summary."
N24='TC-024 the changelog entry says that a ready pull request whose base moved is updated, resolved and checked again'
N29='TC-029 the changelog entry says that a conflicted update whose suite fails gets one review round, not two'
NB='TC-024 the changelog entry says that a conflict of additions in a locked test file keeps both sides instead of stopping the run'
NR='TC-020 the changelog entry says the supervisor retries a run cut by its time limit like a crash'
NEITHER='neither CHANGELOG.md nor a changelog.d/ fragment holds'

# One full copy of the repository; each case copies it again and replaces its CHANGELOG.md and changelog.d/.
BASE230=$WORK/cl230-base
repo_copy "$BASE230"
# filler <n> (stdout): n list items of a long changelog, none of them a sentence a check looks for.
filler() { awk -v n="$1" 'BEGIN {for (i = 1; i <= n; i++) printf "- Filler entry %d of a long changelog, about nothing in particular.\n", i}'; }
# head13 (stdout): 13 lines of a changelog's start, so that the next line printed is line 14.
head13() { printf '# Changelog\n\n## 9.9.9 — 2099-01-01\n\n'; filler 9; }
# case230 <name> (stdin: its CHANGELOG.md): a new copy $WORK/cl230-<name>, CHANGELOG.md from stdin, changelog.d/ with
# only its README; prints the copy's path.
case230() {
  local c=$WORK/cl230-$1
  cp -R "$BASE230" "$c"
  cat >"$c/CHANGELOG.md"
  rm -rf "$c/changelog.d"
  mkdir -p "$c/changelog.d"
  cp "$BASE230/changelog.d/README.md" "$c/changelog.d/README.md"
  printf '%s\n' "$c"
}
# run230 <copy> <test file>: the real test file run in the copy; OUT is its output, ST its exit status.
run230() { OUT=$(bash "$1/tests/$2" </dev/null 2>&1); ST=$?; }
# passed <name> / failed <name>: nothing when OUT reports that check as passed / failed, else the problem and OUT.
passed() { grep -qxF -- "  ok   $1" <<<"$OUT" || printf 'the output does not report "%s" as passed:\n%s\n' "$1" "$OUT"; }
failed() { grep -qxF -- "  FAIL $1" <<<"$OUT" || printf 'the output does not report "%s" as failed:\n%s\n' "$1" "$OUT"; }

C=$(case230 tc001 < <(head13; printf -- '- %s\n' "$S29"; filler 20000))
run230 "$C" merge-update-docs.test.sh
p=$(passed "$N29")
! grep -qF -- "$NEITHER, as a line of its own" <<<"$OUT" || p+=$'\n'"a failure line says the sentence is missing:"$'\n'"$OUT"
expect "#230 TC-001 with the TC-029 sentence on line 14 of a CHANGELOG.md of 20000 more lines, TC-029 passes" "$p"

C=$(case230 tc002-last < <(head13; filler 20000; printf -- '- %s\n' "$S29"))
run230 "$C" merge-update-docs.test.sh
expect "#230 TC-002 with the TC-029 sentence on the last line of a long CHANGELOG.md, TC-029 passes" "$(passed "$N29")"

C=$(case230 tc002-no-newline < <(head13; filler 20000; printf -- '- %s' "$S29"))
run230 "$C" merge-update-docs.test.sh
expect "#230 TC-002 with the TC-029 sentence on a last line without a final newline, followed by changelog.d/README.md, TC-029 passes" \
  "$(passed "$N29")"

C=$(case230 tc002-fragment < <(head13; filler 20000))
printf 'Step: patch\n\n### Changes\n\n- Another change.\n' >"$C/changelog.d/aa.md"
printf 'Step: patch\n\n### Changes\n\n- One more change.\n' >"$C/changelog.d/mm.md"
printf '%s\n' "$S29" >"$C/changelog.d/zz.md"
run230 "$C" merge-update-docs.test.sh
expect "#230 TC-002 with the TC-029 sentence only as a bare line of changelog.d/zz.md, after other fragments, TC-029 passes" \
  "$(passed "$N29")"

C=$(case230 tc002-no-fragment < <(head13; filler 20000; printf -- '- %s\n' "$S29"))
rm -f "$C/changelog.d/README.md"
run230 "$C" merge-update-docs.test.sh
expect "#230 TC-002 with no changelog.d/*.md at all and the TC-029 sentence in CHANGELOG.md, TC-029 passes" "$(passed "$N29")"

C=$(case230 tc003-top < <(printf '# Changelog\n\n- %s\n' "$S24"; filler 20000))
run230 "$C" merge-update-docs.test.sh
expect "#230 TC-003 with the TC-024 sentence on line 3 of a CHANGELOG.md of 20000 more lines, TC-024 passes" "$(passed "$N24")"

C=$(case230 tc003-last < <(head13; filler 20000; printf -- '- %s\n' "$S24"))
run230 "$C" merge-update-docs.test.sh
expect "#230 TC-003 with the TC-024 sentence on the last line of a long CHANGELOG.md, TC-024 passes" "$(passed "$N24")"

C=$(case230 tc004 < <(
  head13
  printf -- '- After a conflicted update of a ready pull request whose suite fails, the change gets two review rounds, not two.\n'
  printf -- '- Note: %s And more.\n' "$S29"
  filler 20000
))
run230 "$C" merge-update-docs.test.sh
p=""
[ "$ST" -ne 0 ] || p="the test file exited 0:"$'\n'"$OUT"
expect "#230 TC-004 with neither the TC-024 nor the TC-029 sentence in a long CHANGELOG.md, tests/merge-update-docs.test.sh exits non-zero" "$p"
p=$(failed "$N24")
grep -qF -- "$NEITHER: $S24" <<<"$OUT" || p+=$'\n'"no line says \"$NEITHER: $S24\""
expect "#230 TC-004 without the TC-024 sentence, TC-024 fails, naming the sentence" "$p"
p=$(failed "$N29")
grep -qF -- "$NEITHER, as a line of its own: $S29" <<<"$OUT" || p+=$'\n'"no line says \"$NEITHER, as a line of its own: $S29\""
expect "#230 TC-004 with only a near miss and the sentence inside a longer line, TC-029 fails, naming the sentence" "$p"

C=$(case230 tc004-empty </dev/null)
run230 "$C" merge-update-docs.test.sh
p=$(failed "$N24")
p+=$(failed "$N29")
expect "#230 TC-004 with an empty CHANGELOG.md and no fragment, TC-024 and TC-029 fail" "$p"

C=$(case230 tc005 < <(printf '# Changelog\n\n- %s\n- %s\n' "$SB" "$SR"; filler 20000))
run230 "$C" base-merge-docs.test.sh
expect "#230 TC-005 with its sentence on line 3 of a long CHANGELOG.md, the changelog check of tests/base-merge-docs.test.sh passes" \
  "$(passed "$NB")"
run230 "$C" run-time-limit.test.sh
expect "#230 TC-005 with its sentence on line 4 of a long CHANGELOG.md, the changelog check of tests/run-time-limit.test.sh passes" \
  "$(passed "$NR")"

C=$(case230 tc005-absent < <(head13; filler 20000))
run230 "$C" base-merge-docs.test.sh
p=$(failed "$NB")
grep -qF -- "$NEITHER: $SB" <<<"$OUT" || p+=$'\n'"no line says \"$NEITHER: $SB\""
expect "#230 TC-005 without its sentence, the changelog check of tests/base-merge-docs.test.sh fails, naming it" "$p"
run230 "$C" run-time-limit.test.sh
p=$(failed "$NR")
grep -qF -- "neither CHANGELOG.md nor a changelog.d/ fragment says: $SR" <<<"$OUT" ||
  p+=$'\n'"no line says \"neither CHANGELOG.md nor a changelog.d/ fragment says: $SR\""
expect "#230 TC-005 without its sentence, the changelog check of tests/run-time-limit.test.sh fails, naming it" "$p"

p=""
for pair in "merge-update-docs.test.sh:$S24" "merge-update-docs.test.sh:$N24" "merge-update-docs.test.sh:$S29" \
  "merge-update-docs.test.sh:$N29" "base-merge-docs.test.sh:$SB" "base-merge-docs.test.sh:$NB" \
  "run-time-limit.test.sh:$SR" "run-time-limit.test.sh:$NR"; do
  grep -qF -- "${pair#*:}" "$ROOT/tests/${pair%%:*}" || p+="tests/${pair%%:*} no longer holds: ${pair#*:}"$'\n'
done
expect "#230 TC-007 the three changelog checks still hold the sentences they assert and their test names" "$p"

p=$(OUT=$(cat "$WORK/release-1.log") && passed "$N29")
expect "#230 TC-006 in the whole suite on a copy of the repository, tests/merge-update-docs.test.sh reports TC-029 as passed" "$p"

# The entry is changelog.d/230.md until the daily release moves it into CHANGELOG.md: both are read together.
# entry230 <file>... (stdout): the lines of those files that say it (one list item each, in a fragment as in CHANGELOG.md).
entry230() { cat -- "$@" | grep -iF 'changelog check' | grep -iF 'top of' | grep -iwF 'long'; }
files=("$ROOT/CHANGELOG.md")
for f in "$ROOT"/changelog.d/*.md; do [ ! -f "$f" ] || [ "$(basename -- "$f")" = README.md ] || files+=("$f"); done
entry=$(entry230 "${files[@]}")
p=""
[ -n "$entry" ] ||
  p="no release section of CHANGELOG.md nor fragment of changelog.d/ says that changelog checks no longer fail when their text sits near the top of a long changelog"
expect "#230 TC-008 CHANGELOG.md or a changelog.d/ fragment says changelog checks no longer fail when their text sits near the top of a long changelog" "$p"

F230=$ROOT/changelog.d/230.md
p=""
if [ -f "$F230" ]; then
  first=""
  IFS= read -r first <"$F230" || true
  [ "$first" = 'Step: patch' ] || p+="changelog.d/230.md starts with '$first', not 'Step: patch'"$'\n'
  msg=$(bash "$ROOT/tools/release.sh" check "$F230" 2>&1) || p+="tools/release.sh check refuses changelog.d/230.md: $msg"$'\n'
  awk '/^### Changes$/ {on = 1; next} /^### / {on = 0} on && /^- /' "$F230" | grep -iF 'changelog check' >/dev/null ||
    p+="the Changes section of changelog.d/230.md has no item about changelog checks"$'\n'
  [ -z "$(entry230 "$ROOT/CHANGELOG.md")" ] ||
    p+="CHANGELOG.md already holds the entry while changelog.d/230.md is pending"$'\n'
else
  [ -n "$entry" ] || p+="changelog.d/230.md does not exist and CHANGELOG.md holds no release of its entry"$'\n'
fi
others=$(compgen -G "$ROOT/changelog.d/230?*.md" || true)
[ -z "$others" ] || p+="a second fragment of #230 exists: $others"$'\n'
expect "#230 TC-008 changelog.d/230.md, while pending, is the one patch fragment of #230 that tools/release.sh check accepts" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
