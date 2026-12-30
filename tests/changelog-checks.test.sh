#!/usr/bin/env bash
# Changelog checks read the section of their own version (#129, FR-CLCHECK-001 to FR-CLCHECK-008): the topmost-section
# guard (tests/changelog-guard.sh) on fixture test folders, the guard on the repository's own tests, #76's check on
# changelogs with newer sections on top, and the offline suite (tests/run.sh) on copies of the repository. Also #217
# (FR-CLCHECK-008, FR-CLCHECK-012): the fragment changelog.d/129.md and what the technical specification says of it.
# #216 (FR-CLCHECK-013, FR-CLCHECK-014): a Node check that reads CHANGELOG.md into a variable and splits it on a later line.
# #255 (FR-CLCHECK-015 to FR-CLCHECK-017): a Node fixture changelog read from a temporary directory in more forms.
# #256 (FR-CLCHECK-018, FR-CLCHECK-019): an mkdtempSync import or an unused temporary directory exempts no repository read.
# #270 (FR-CLCHECK-019, FR-CLCHECK-020): the #256 documents say the change leaves the patch fragment changelog.d/256.md.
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
MSG='reads the topmost section of CHANGELOG.md by position; read the section of its own version (## <version>)'
# exactly <dir> <file:line>...: nothing when the guard exits 1 on the folder and prints exactly one report line per
# file:line given, in that order, and no other line; else the problems.
exactly() {
  local d=$1 n want=""
  shift
  for n in "$@"; do want+="$d/$n: $MSG"$'\n'; done
  want=${want%$'\n'}
  guard "$d"
  [ "$ST" -eq 1 ] || echo "the guard exited $ST, not 1"
  [ "$OUT" = "$want" ] || printf 'it printed:\n%s\nexpected:\n%s\n' "$OUT" "$want"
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

echo "a Node topmost read split over two statements (#216, FR-CLCHECK-013)"
# R: the changelog read into a variable, line 3 of most fixtures below.
IFS= read -r R <<'EOF'
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
EOF

D=$WORK/tc015/tests
fx "$D/top.test.mjs" <<'EOF'
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m)[1];

test('the newest entry names the monorepo guide', () => {
  if (!/monorepo/i.test(top)) throw new Error('no monorepo entry');
});
EOF
expect "TC-015 the changelog read into text on line 3 and text.split(/^## /m)[1] on line 4: the guard fails with exactly one line naming top.test.mjs:4" \
  "$(exactly "$D" top.test.mjs:4)"

D=$WORK/tc016/tests
fx "$D/top.test.mjs" <<'EOF'
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const sections = text.split(/^## /m);
const top = sections[1];

test('the newest entry names the monorepo guide', () => {
  if (!/monorepo/i.test(top)) throw new Error('no monorepo entry');
});
EOF
expect "TC-016 the split of the changelog text kept in sections on line 4 and sections[1] on line 5: the guard names top.test.mjs:5 only" \
  "$(exactly "$D" top.test.mjs:5)"

# The other forms of a topmost read of the changelog text, each on line 4 of its own fixture.
fx "$WORK/tc017-variants.txt" <<'EOF'
const top = text.split(/^## /m).slice(1)[0];
const top = text.split(/^## /m).slice(1).shift();
const top = text.split(/^## /m).shift();
const top = text.split(/^## /m).at(1);
const top = text.split(/^## /m).slice(1).at(0);
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc017-$i/tests
  mkdir -p "$D"
  printf "import { readFileSync } from 'node:fs';\n// A two-statement topmost read, variant %s.\n%s\n%s\n" "$i" "$R" "$line" >"$D/top.test.mjs"
  expect "TC-017 the changelog text read on line 3 and \`$line\` on line 4 fails the guard, naming top.test.mjs:4" \
    "$(exactly "$D" top.test.mjs:4)"
done <"$WORK/tc017-variants.txt"

# A split sliced from 1 kept in sections on line 4, its first element taken on line 5.
fx "$WORK/tc018-variants.txt" <<'EOF'
const top = sections[0];
const top = sections.at(0);
const top = sections.shift();
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc018-$i/tests
  mkdir -p "$D"
  printf "import { readFileSync } from 'node:fs';\n// A sliced split of the changelog text, variant %s.\n%s\n%s\n%s\n" \
    "$i" "$R" 'const sections = text.split(/^## /m).slice(1);' "$line" >"$D/top.test.mjs"
  expect "TC-018 text.split(/^## /m).slice(1) kept in sections on line 4 and \`$line\` on line 5 fails the guard, naming top.test.mjs:5 only" \
    "$(exactly "$D" top.test.mjs:5)"
done <"$WORK/tc018-variants.txt"

D=$WORK/tc019-literal/tests
fx "$D/top.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
const changelog = readFileSync('../CHANGELOG.md', 'utf8');
const top = changelog.split(/^## /m)[1];
EOF
expect "TC-019 const changelog = readFileSync('../CHANGELOG.md', 'utf8') and changelog.split(/^## /m)[1] on line 3: the guard names top.test.mjs:3" \
  "$(exactly "$D" top.test.mjs:3)"

D=$WORK/tc019-fs/tests
fx "$D/top.test.mjs" <<'EOF'
import fs from 'node:fs';
let log = fs.readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');

const top = log.split(/^## /m)[1];
EOF
expect "TC-019 let log = fs.readFileSync(new URL('../CHANGELOG.md', ...)) and log.split(/^## /m)[1] on line 4: the guard names top.test.mjs:4" \
  "$(exactly "$D" top.test.mjs:4)"

D=$WORK/tc019-join/tests
fx "$D/top.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const root = join(dirname(fileURLToPath(import.meta.url)), '..');
var notes = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');
const top = notes.split(/^## /m)[1];
EOF
expect "TC-019 var notes = readFileSync(join(root, 'CHANGELOG.md'), 'utf8') and notes.split(/^## /m)[1] on line 6: the guard names top.test.mjs:6" \
  "$(exactly "$D" top.test.mjs:6)"

D=$WORK/tc019-star/tests
fx "$D/top.test.mjs" <<'EOF'
import * as fs from 'fs';
const body = fs.readFileSync('../CHANGELOG.md', 'utf8');
const top = body.split(/^## /m)[1];
EOF
expect "TC-019 const body = fs.readFileSync('../CHANGELOG.md', 'utf8') (fs imported from 'fs') and body.split(/^## /m)[1] on line 3: the guard names top.test.mjs:3" \
  "$(exactly "$D" top.test.mjs:3)"

# Reads of the changelog text that the guard must not refuse (FR-CLCHECK-007), each on line 4 of its own fixture.
fx "$WORK/tc020-variants.txt" <<'EOF'
const own = text.split(/^## 1\.3\.0( |$)/m)[1];
const own = text.split(/^## /m).find((s) => s.startsWith('1.3.0'));
const at = text.indexOf('## 1.3.0');
const above = text.split('## 1.2.0')[0];
const has = /foo/.test(text);
const named = text.includes('topmost');
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc020-$i/tests
  mkdir -p "$D"
  printf "import { readFileSync } from 'node:fs';\n// A read of the changelog text that names its version, variant %s.\n%s\n%s\n" "$i" "$R" "$line" >"$D/own.test.mjs"
  expect "TC-020 the changelog text read on line 3 and \`$line\` on line 4 passes the guard silently" "$(passes "$D")"
done <"$WORK/tc020-variants.txt"

D=$WORK/tc021/tests
fx "$D/own.test.mjs" <<'EOF'
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const sections = text.split(/^## /m);
const own = sections.find((s) => s.startsWith('1.3.0'));
const notes = sections.filter((s) => s.includes('monorepo'));
let n = 0;
for (const s of sections) if (s.includes('guard')) n++;
const count = sections.length;

test('the 1.3.0 entry exists', () => {
  if (!own || !notes || n < 0 || count < 1) throw new Error('no entry');
});
EOF
expect "TC-021 a split of the changelog text used through find, filter, for ... of and length passes the guard silently" "$(passes "$D")"

D=$WORK/tc022-tmp/tests
fx "$D/fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
const dir = mkdtempSync(join(tmpdir(), 'cl-'));
writeFileSync(join(dir, 'CHANGELOG.md'), '# Changelog\n\n## 2.0.0\n\nNew.\n');
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-022 a text read from a temporary fixture CHANGELOG.md (join(dir, ...) after mkdtempSync) and split by position passes the guard silently" \
  "$(passes "$D")"

D=$WORK/tc022-readme/tests
fx "$D/readme.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
const text = readFileSync('../README.md', 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-022 a text read from README.md and split by position passes the guard silently" "$(passes "$D")"

D=$WORK/tc023-other/tests
fx "$D/two.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
// Two texts: the changelog and another file.
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const other = readFileSync('x.txt', 'utf8');
const top = other.split(/^## /m)[1];
EOF
expect "TC-023 the first section of another file's text (other, read from x.txt) passes the guard silently" "$(passes "$D")"

D=$WORK/tc023-text/tests
fx "$D/two.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
// Two texts: the changelog and another file.
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const other = readFileSync('x.txt', 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-023 with another text read in between, the first section of the changelog text on line 5 fails the guard, naming two.test.mjs:5" \
  "$(exactly "$D" two.test.mjs:5)"

D=$WORK/tc024/tests
fx "$D/a.test.mjs" <<'EOF'
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');

test('the newest entry', () => {
  const top = text.split(/^## /m).slice(1)[0];
  if (!top) throw new Error('no entry');
});
EOF
fx "$D/b.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const own = text.split(/^## /m).find((s) => s.startsWith('1.3.0'));
// The newest section, read again in one statement.
const first = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8').split(/^## /m)[1];

// And from the text read above.
const sections = text.split(/^## /m);
const top = sections[1];
EOF
expect "TC-024 topmost reads in two files are named exactly a.test.mjs:6, b.test.mjs:5 (one statement) and b.test.mjs:9 (two statements), in that order" \
  "$(exactly "$D" a.test.mjs:6 b.test.mjs:5 b.test.mjs:9)"
guard "$D"
first=$OUT
guard "$D"
p=""
[ "$OUT" = "$first" ] || p=$(printf 'the second run printed something else:\n%s\n---\n%s\n' "$first" "$OUT")
expect "TC-024 a second run of the guard on the same folder prints the same lines" "$p"

D=$WORK/tc025/tests
fx "$D/a.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
// The changelog text, for the other tests.
export const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
EOF
fx "$D/b.test.mjs" <<'EOF'
import { text } from './a.test.mjs';
// The changelog text comes from another file.
const top = text.split(/^## /m)[1];
EOF
expect "TC-025 a topmost read of a text imported from another test file that reads the changelog passes the guard silently (documented limit)" \
  "$(passes "$D")"

D=$WORK/tc026/tests
fx "$D/later.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
// A split of a text read below, not before.
const top = (text) => text.split(/^## /m)[1];
// The changelog.

const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
EOF
expect "TC-026 text.split(/^## /m)[1] on line 3 with the changelog read into text only on line 6 passes the guard silently" "$(passes "$D")"

D=$WORK/tc027/tests
fx "$D/top.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
// A two-statement topmost read.
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m)[1];
EOF
fx "$D/node.test.sh" <<'EOF'
#!/usr/bin/env bash
node --input-type=module -e "
import { readFileSync } from 'node:fs';
const text = readFileSync('CHANGELOG.md', 'utf8');
const top = text.split(/^## /m)[1];
if (!top) process.exit(1);
"
EOF
fx "$D/helper.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
export const top = text.split(/^## /m)[1];
EOF
fx "$D/notes.md" <<'EOF'
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m)[1];
EOF
fx "$D/sub/old.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-027 of a .test.sh, helper.mjs, notes.md, a subfolder and top.test.mjs holding the two-statement read, only top.test.mjs:4 is refused" \
  "$(exactly "$D" top.test.mjs:4)"

expect "TC-028 the guard on the repository's own tests/ exits 0 and prints nothing, the two-statement fixtures of this file included" \
  "$(passes "$ROOT/tests")"
OUT=$(bash "$GUARD" 2>&1)
ST=$?
p=""
[ "$ST" -eq 0 ] || p+="the guard exited $ST"$'\n'
[ -z "$OUT" ] || p+="it printed:"$'\n'"$OUT"
expect "TC-028 the guard without an argument scans the repository's tests/, exits 0 and prints nothing" "$p"

echo "the known limit and the changelog entry of #216 (FR-CLCHECK-014)"
# not_seen (stdin: a text): its sentences that say what the guard does not see, one per line (not a requirement
# saying the limit "no longer" lists something).
not_seen() { tr '\n' ' ' | sed 's/\. /.\n/g' | grep -iE 'not seen|not see' | grep -viF 'no longer'; }
# limit_problems <name> (stdin: a text): nothing when its known limit lists a single statement over several lines, a
# heading pattern built in a variable and a text passed through another file, and not the two-statement Node read.
limit_problems() {
  local s
  s=$(not_seen)
  [ -n "$s" ] || { echo "$1 has no sentence saying what the guard does not see"; return; }
  grep -iE 'two[ -]statements?|later (line|statement)|into a variable|spread over several lines' <<<"$s" | sed "s|^|$1 still lists: |"
  grep -iF 'single statement' <<<"$s" | grep -iF 'heading pattern' | grep -iqF 'another file' ||
    echo "$1: no sentence of its limit lists a single statement over several lines, a heading pattern built in a variable and a text passed through another file"
}
p=$(awk 'NR > 1 && /^#/ {sub(/^# ?/, ""); print; next} NR > 1 {exit}' "$GUARD" | limit_problems "the header of tests/changelog-guard.sh")
for f in functional technical; do
  q=$(limit_problems "docs/specifications/changelog-checks/$f.md" <"$ROOT/docs/specifications/changelog-checks/$f.md")
  [ -z "$q" ] || p+=${p:+$'\n'}$q
done
expect "TC-031 the known limit of the guard's header, functional.md and technical.md no longer lists the two-statement Node read and still lists the other three" "$p"

# words_216 (stdin: an entry): true when it says the guard refuses a Node check reading CHANGELOG.md into a variable
# and taking its topmost section on a later line.
words_216() { tr '\n' ' ' | grep -iF 'node' | grep -F 'CHANGELOG.md' | grep -iF 'variable' | grep -iF 'topmost' | grep -iqF 'later line'; }
p="" frag="" released=no
for f in "$ROOT"/changelog.d/*.md; do
  [ -f "$f" ] && [ "$(basename -- "$f")" != README.md ] || continue
  ! words_216 <"$f" || frag=$f
done
while IFS= read -r s; do
  ! words_216 <<<"$s" || released=yes
done < <(awk '/^## / {if (s != "") print s; s = $0; next} {s = s " " $0} END {if (s != "") print s}' "$ROOT/CHANGELOG.md")
if [ -n "$frag" ]; then
  p=$(bash "$ROOT/tools/release.sh" check "$frag" 2>&1) || p=${p:-"tools/release.sh check refuses $frag"}
elif [ "$released" = no ]; then
  p="no fragment of changelog.d/ nor release section of CHANGELOG.md says the guard refuses a Node check that reads CHANGELOG.md into a variable and takes its topmost section on a later line"
fi
expect "TC-032 a well-formed changelog.d/ fragment (or a release section of CHANGELOG.md) says the guard now refuses a Node check reading CHANGELOG.md into a variable and taking its topmost section on a later line" "$p"

echo "a Node fixture changelog in a temporary directory (#255, FR-CLCHECK-015, FR-CLCHECK-016)"
# J: the read of the changelog through join(dir, ...), and T: its topmost read; lines of the fixtures built by printf.
IFS= read -r J <<'EOF'
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
EOF
IFS= read -r T <<'EOF'
const top = text.split(/^## /m)[1];
EOF
IMP="import { mkdtempSync, readFileSync, realpathSync } from 'node:fs';"

D=$WORK/tc033/tests
fx "$D/fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync, realpathSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = realpathSync(mkdtempSync(join(tmpdir(), 'x-')));
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-033 a changelog read through join(dir, ...) with dir = realpathSync(mkdtempSync(...)) and split by position passes the guard silently" \
  "$(passes "$D")"

# Each assignment of dir on line 3 of its own fixture, then the read on line 4 and the topmost read on line 5.
fx "$WORK/tc034-variants.txt" <<'EOF'
const dir = mkdtempSync(join(tmpdir(), 'x-'));
let dir = mkdtempSync(join(tmpdir(), 'x-'));
var dir = mkdtempSync(join(tmpdir(), 'x-'));
const dir = await fs.mkdtemp(join(os.tmpdir(), 'x-'));
const dir = await mkdtemp(join(tmpdir(), 'x-'));
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc034-$i/tests
  mkdir -p "$D"
  printf "%s\n// A temporary directory, variant %s.\n%s\n%s\n%s\n" "$IMP" "$i" "$line" "$J" "$T" >"$D/fixture.test.mjs"
  expect "TC-034 \`$line\` on line 3, the changelog read from it on line 4 and split by position on line 5 passes the guard silently" \
    "$(passes "$D")"
done <"$WORK/tc034-variants.txt"

D=$WORK/tc035/tests
fx "$D/fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
let dir;
beforeEach(() => {
  dir = mkdtempSync(join(tmpdir(), 'x-'));
});
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-035 let dir; on line 3, dir = mkdtempSync(...) on line 5 and the changelog read from join(dir, ...) split by position on line 8 passes the guard silently" \
  "$(passes "$D")"

# A read whose first path argument is the temporary directory itself, on line 3 of its own fixture.
fx "$WORK/tc036-variants.txt" <<'EOF'
const text = readFileSync(join(tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(join(os.tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(resolve(tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(resolve(os.tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(path.join(tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(path.join(os.tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(path.resolve(tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
const text = readFileSync(path.resolve(os.tmpdir(), 'x', 'CHANGELOG.md'), 'utf8');
EOF
i=0
while IFS= read -r line; do
  i=$((i + 1))
  D=$WORK/tc036-$i/tests
  mkdir -p "$D"
  printf "%s\n// A read under the temporary directory, variant %s.\n%s\n%s\n" "$IMP" "$i" "$line" "$T" >"$D/fixture.test.mjs"
  expect "TC-036 \`$line\` on line 3 and the topmost read of its text on line 4 passes the guard silently" "$(passes "$D")"
done <"$WORK/tc036-variants.txt"

D=$WORK/tc037/tests
fx "$D/repo.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const root = process.cwd();
const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-037 root = process.cwd() and the changelog read from join(root, ...) split by position on line 5: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc037-resolve/tests
fx "$D/repo.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
const root = process.cwd();
const text = readFileSync(resolve(root, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-037 root = process.cwd() and the changelog read from resolve(root, ...) split by position on line 5: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc038-literal/tests
fx "$D/repo.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = mkdtempSync(join(tmpdir(), 'x-'));
const text = readFileSync(join('..', 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-038 a changelog read from join('..', 'CHANGELOG.md') split by position on line 5, with a temporary directory in the file: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc038-url/tests
fx "$D/repo.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = mkdtempSync(join(tmpdir(), 'x-'));
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-038 a changelog read from new URL('../CHANGELOG.md', import.meta.url) split by position on line 5, with a temporary directory in the file: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc038-url-tmp/tests
fx "$D/repo.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = mkdtempSync(join(tmpdir(), 'x-'));
const text = readFileSync(new URL('CHANGELOG.md', pathToFileURL(dir + '/')), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-038 a changelog read from new URL('CHANGELOG.md', pathToFileURL(dir + '/')) with dir a mkdtempSync directory, split by position on line 5: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc039-env/tests
fx "$D/repo.test.mjs" <<'EOF'
import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = process.env.DIR;
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-039 mkdtempSync and tmpdir named only in imports, dir = process.env.DIR and the changelog read from join(dir, ...) split on line 5: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc039-unused/tests
fx "$D/repo.test.mjs" <<'EOF'
import { mkdtemp } from 'node:fs/promises';
import { tmpdir } from 'node:os';
const scratch = join(tmpdir(), 'x-');
const text = readFileSync(join(process.cwd(), 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-039 mkdtemp and tmpdir named only in imports, a join(tmpdir(), ...) that is not the read's first argument and the changelog split on line 5: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc040-after/tests
fx "$D/repo.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
let dir;
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
// The temporary directory, assigned after the read.
dir = mkdtempSync(join(tmpdir(), 'x-'));
EOF
expect "TC-040 dir = mkdtempSync(...) on line 7, after the changelog read from join(dir, ...) and its split on line 5: the guard prints exactly repo.test.mjs:5" \
  "$(exactly "$D" repo.test.mjs:5)"

D=$WORK/tc040-before/tests
fx "$D/fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
let dir;
dir = mkdtempSync(join(tmpdir(), 'x-'));
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-040 with dir = mkdtempSync(...) moved before the changelog read from join(dir, ...), the file passes the guard silently" \
  "$(passes "$D")"

D=$WORK/tc041/tests
fx "$D/a.test.mjs" <<'EOF'
import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = mkdtempSync(join(tmpdir(), 'x-'));
EOF
fx "$D/b.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const dir = process.env.DIR;
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-041 dir a temporary directory in a.test.mjs only, and b.test.mjs splitting the changelog read from join(dir, ...) on line 5: the guard prints exactly b.test.mjs:5" \
  "$(exactly "$D" b.test.mjs:5)"

D=$WORK/tc042/tests
fx "$D/mixed.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
const tmp = mkdtempSync(join(tmpdir(), 'x-'));
const a = readFileSync(join(tmp, 'CHANGELOG.md'), 'utf8');
const topA = a.split(/^## /m)[1];
const root = process.cwd();
const b = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');
const topB = b.split(/^## /m)[1];
EOF
expect "TC-042 a fixture changelog split on line 5 and the repository's split on line 8 in one file: the guard prints exactly mixed.test.mjs:8" \
  "$(exactly "$D" mixed.test.mjs:8)"
guard "$D"
first=$OUT
guard "$D"
p=""
[ "$OUT" = "$first" ] || p=$(printf 'the second run printed something else:\n%s\n---\n%s\n' "$first" "$OUT")
expect "TC-042 a second run of the guard on the mixed file prints the same line" "$p"

D=$WORK/tc043/tests
fx "$D/fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
let dir = mkdtempSync(join(tmpdir(), 'x-'));
dir = process.cwd();
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-043 let dir = mkdtempSync(...) reassigned to process.cwd() before the changelog read from join(dir, ...): the file passes the guard silently (documented limit)" \
  "$(passes "$D")"

D=$WORK/tc044/tests
fx "$D/mixed.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync, realpathSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = realpathSync(mkdtempSync(join(tmpdir(), 'x-')));
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const own = text.split(/^## 1\.3\.0( |$)/m);
const has = text.includes('x');
const top = text.split(/^## /m)[1];
const repo = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const newest = repo.split(/^## /m)[1];
EOF
expect "TC-044 a fixture text selected by heading, searched and split by position, and a repository text split by position on line 9: the guard prints exactly mixed.test.mjs:9" \
  "$(exactly "$D" mixed.test.mjs:9)"

expect "TC-045 the guard on the repository's own tests/ exits 0 and prints nothing, supervisor.test.mjs and the #255 fixtures of this file included" \
  "$(passes "$ROOT/tests")"
OUT=$(bash "$GUARD" 2>&1)
ST=$?
p=""
[ "$ST" -eq 0 ] || p+="the guard exited $ST"$'\n'
[ -z "$OUT" ] || p+="it printed:"$'\n'"$OUT"
expect "TC-045 the guard without an argument on the repository's tests/ exits 0 and prints nothing" "$p"

echo "the guard's documentation and the changelog entry of #255 (FR-CLCHECK-017)"
# forms_problems <name> (stdin: a text): nothing when it names mkdtempSync, mkdtemp, tmpdir, a temporary directory, the
# wrapped form, the separately assigned form and os.tmpdir(); else one line per missing item.
forms_problems() {
  local s
  s=$(tr '\n' ' ')
  grep -qF 'mkdtempSync' <<<"$s" || echo "$1 does not name mkdtempSync"
  grep -qE 'mkdtemp([^S]|$)' <<<"$s" || echo "$1 does not name mkdtemp"
  grep -qF 'tmpdir' <<<"$s" || echo "$1 does not name tmpdir"
  grep -qiF 'temporary directory' <<<"$s" || echo "$1 does not say temporary directory"
  grep -qiF 'wrapped' <<<"$s" || echo "$1 does not name the wrapped form"
  grep -qiE 'separate(ly)?' <<<"$s" || echo "$1 does not name the form assigned on a separate line"
  grep -qF 'os.tmpdir()' <<<"$s" || echo "$1 does not name os.tmpdir()"
}
p=$(awk 'NR > 1 && /^#/ {sub(/^# ?/, ""); print; next} NR > 1 {exit}' "$GUARD" | forms_problems "the header of tests/changelog-guard.sh")
q=$(awk '/^6\. / {on = 1; print; next} on && NF && !/^ / {exit} on' "$ROOT/docs/specifications/changelog-checks/technical.md" |
  forms_problems "pattern 6 of docs/specifications/changelog-checks/technical.md")
[ -z "$q" ] || p+=${p:+$'\n'}$q
expect "TC-048 the guard's header comment and pattern 6 of technical.md name mkdtempSync, mkdtemp, tmpdir, the temporary directory, the wrapped and separately assigned forms and os.tmpdir()" "$p"

# words_255 (stdin: an entry): true when it names the changelog guard, a temporary directory and mkdtempSync.
words_255() { tr '\n' ' ' | grep -iF 'changelog guard' | grep -iF 'temporary directory' | grep -qF 'mkdtempSync'; }
F255=$ROOT/changelog.d/255.md
p=""
if [ -f "$F255" ]; then
  [ -s "$F255" ] || p+="changelog.d/255.md is empty"$'\n'
  first=""
  IFS= read -r first <"$F255" || true
  [ "$first" = 'Step: patch' ] || p+="changelog.d/255.md starts with '$first', not 'Step: patch'"$'\n'
  awk '/^### / {on = ($0 == "### Changes"); next} on && /^- /' "$F255" | grep -q . ||
    p+="changelog.d/255.md has no '- ' entry under ### Changes"$'\n'
  words_255 <"$F255" || p+="changelog.d/255.md does not name the changelog guard, a temporary directory and mkdtempSync"$'\n'
  msg=$(bash "$ROOT/tools/release.sh" check "$F255" 2>&1) || p+="tools/release.sh check refuses changelog.d/255.md: $msg"$'\n'
else
  released=no
  while IFS= read -r s; do
    ! words_255 <<<"$s" || released=yes
  done < <(awk '/^## / {if (s != "") print s; s = $0; next} {s = s " " $0} END {if (s != "") print s}' "$ROOT/CHANGELOG.md")
  [ "$released" = yes ] ||
    p="changelog.d/255.md does not exist and no release section of CHANGELOG.md names the changelog guard, a temporary directory and mkdtempSync"
fi
expect "TC-049 changelog.d/255.md (or its release section of CHANGELOG.md) is a patch entry under ### Changes naming the changelog guard, a temporary directory and mkdtempSync" "$p"

echo "an mkdtempSync import or an unused temporary directory before a repository read (#256, FR-CLCHECK-016, FR-CLCHECK-018)"
D256A=$WORK/tc050/tests
fx "$D256A/top.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
const root = process.cwd();
const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-050 mkdtempSync named only in the import of line 1 and the changelog read from join(root, ...) split on line 5: the guard prints exactly top.test.mjs:5" \
  "$(exactly "$D256A" top.test.mjs:5)"

D256B=$WORK/tc051/tests
fx "$D256B/top.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
const root = process.cwd();
const dir = mkdtempSync(join(tmpdir(), 'x-'));
const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-051 an unused dir = mkdtempSync(...) on line 5 and the changelog read from join(root, ...) split on line 7: the guard prints exactly top.test.mjs:7" \
  "$(exactly "$D256B" top.test.mjs:7)"

p=""
for pair in "$D256A:top.test.mjs:5" "$D256B:top.test.mjs:7"; do
  d=${pair%%:*}
  for run in 1 2; do
    q=$(exactly "$d" "${pair#*:}")
    [ -z "$q" ] || p+="run $run on the fixture $(basename -- "$(dirname -- "$d")") (want ${pair#*:}):"$'\n'"$q"$'\n'
  done
done
expect "TC-052 two runs of the guard on each of the TC-050 and TC-051 fixtures each exit 1 and print the same single line naming the split" "$p"

D=$WORK/tc053/tests
fx "$D/fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
const root = process.cwd();
const dir = mkdtempSync(join(tmpdir(), 'x-'));
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
EOF
expect "TC-053 the TC-051 fixture with the changelog read from join(dir, ...) instead of join(root, ...) passes the guard silently" \
  "$(passes "$D")"

expect "TC-054 the guard on the repository's own tests/ exits 0 and prints nothing, the #256 fixtures of this file included" \
  "$(passes "$ROOT/tests")"
OUT=$(bash "$GUARD" 2>&1)
ST=$?
p=""
[ "$ST" -eq 0 ] || p+="the guard exited $ST"$'\n'
[ -z "$OUT" ] || p+="it printed:"$'\n'"$OUT"
expect "TC-054 the guard without an argument on the repository's tests/ exits 0 and prints nothing" "$p"

# The files of this change: those of the commits of the branch whose message names #256 (none once it is merged).
# Every change leaves its changelog fragment (the green gate); a tests-only change is a patch step. Once the daily
# release has removed the fragment, there is nothing left to check about it.
p=""
if [ -f "$ROOT/changelog.d/256.md" ]; then
  [ "$(head -n 1 "$ROOT/changelog.d/256.md")" = "Step: patch" ] ||
    p+="changelog.d/256.md does not start with 'Step: patch': a tests-only change is a patch step"$'\n'
fi
if git -C "$ROOT" rev-parse --verify -q main >/dev/null 2>&1; then
  changed=$(git -C "$ROOT" log --format= --name-only -E --grep='#256([^0-9]|$)' main..HEAD 2>&1 | sort -u)
  q=$(grep -v -xE 'tests/changelog-checks\.test\.sh|changelog\.d/256\.md|docs/.*|' <<<"$changed" |
    sed 's/^/the change of #256 edits /')
  [ -z "$q" ] || p+=$q$'\n'
  expect "TC-055 the change of #256 edits only tests/changelog-checks.test.sh, docs/ and its patch fragment changelog.d/256.md (not tests/changelog-guard.sh)" "$p"
else
  expect "TC-055 changelog.d/256.md, when present, is a patch step (the diff check skipped: the branch main is not available)" "$p"
fi

echo "the #256 documents say the change leaves a patch fragment (#270, FR-CLCHECK-019, FR-CLCHECK-020)"
F270=$ROOT/docs/specifications/changelog-checks/functional.md
T270=$ROOT/docs/specifications/changelog-checks/technical.md
Q270=$ROOT/docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md
# unread <file>...: one line per file that is missing or empty, so that a search finding nothing proves something.
unread() { local f; for f in "$@"; do [ -s "$f" ] || echo "${f#"$ROOT"/} is missing or empty"; done; }
# The places of the documents that state the change of #256 and its fragment, read below through ${!place}.
t256=$(awk '/^## / {on = ($0 ~ /^## Change #256/)} on' "$T270")
# shellcheck disable=SC2034
{
  t_ts016=$(grep -E '^\| TS-CLCHECK-016 \|' "$T270")
  t_after_files=$(awk '/^\| File \|/ {table = 1; next} table && /^\|/ {next} table && NF {print; exit}' <<<"$t256")
  q_tc055=$(grep -E '^\| TC-055 \|' "$Q270")
  q_cov019=$(grep -E '^\| FR-CLCHECK-019 \|' "$Q270")
  f_fr019=$(grep -E '^- \*\*FR-CLCHECK-019\*\*' "$F270")
  f_accept=$(grep -E '^- The change of #256 ' "$F270")
}

p=$(unread "$T270" "$Q270")
for pair in "the #256 section of technical.md:$t256" "${Q270#"$ROOT"/}:$(cat -- "$Q270" 2>/dev/null)"; do
  grep -inF 'no fragment' <<<"${pair#*:}" | sed "s|^|${pair%%:*} still says no fragment: |"
done >"$WORK/tc056.txt"
for f in "$T270" "$Q270"; do
  grep -inE 'No `changelog\.d/256\.md`|`changelog\.d/256\.md` does not exist' "$f" | sed "s|^|${f#"$ROOT"/} still denies the fragment: |"
done >>"$WORK/tc056.txt"
[ ! -s "$WORK/tc056.txt" ] || p+=${p:+$'\n'}$(cat "$WORK/tc056.txt")
expect "TC-056 technical.md (its #256 section) and the #256 testcases.md no longer say 'no fragment', 'No \`changelog.d/256.md\`' or '\`changelog.d/256.md\` does not exist'" "$p"

# place_problems <name> <text> <literal>...: one line per literal the place does not contain (or when it is empty).
place_problems() {
  local name=$1 text=$2 w
  shift 2
  [ -n "$text" ] || { echo "$name: nothing extracted"; return; }
  for w in "$@"; do grep -qF -- "$w" <<<"$text" || echo "$name does not contain $w: $text"; done
}
p=""
for place in q_tc055 q_cov019 t_ts016 t_after_files; do
  q=$(place_problems "$place" "${!place}" 'changelog.d/256.md' 'Step: patch')
  [ -z "$q" ] || p+=${p:+$'\n'}$q
done
expect "TC-057 the TC-055 and FR-CLCHECK-019 coverage rows of the #256 testcases.md, the TS-CLCHECK-016 row and the sentence after the #256 Files to change table of technical.md name changelog.d/256.md and Step: patch" "$p"

p=""
for place in q_tc055 t_ts016; do
  q=$(place_problems "$place" "${!place}" 'changelog.d/256.md' 'tests/changelog-checks.test.sh' 'docs/' 'only')
  [ -z "$q" ] || p+=${p:+$'\n'}$q
done
expect "TC-058 the TC-055 row of the #256 testcases.md and the TS-CLCHECK-016 row of technical.md say the fragment is the only file outside tests/changelog-checks.test.sh and docs/" "$p"

# selection_problems <name> <text>: nothing when the place selects the files by the commits whose message names #256,
# and does not make the diff against main the selection rule.
selection_problems() {
  [ -n "$2" ] || { echo "$1: nothing extracted"; return; }
  grep -iF 'commit' <<<"$2" | grep -iF 'message' | grep -qF '#256' ||
    echo "$1 does not say the change's files are those of the commits whose message names #256: $2"
  ! sed -E 's/not (from )?(the )?(whole )?diff against//gI' <<<"$2" | grep -qiE 'diff against|git diff' ||
    echo "$1 still takes the change's files from the diff against main: $2"
}
p=""
for place in q_tc055 t_ts016; do
  q=$(selection_problems "$place" "${!place}")
  [ -z "$q" ] || p+=${p:+$'\n'}$q
done
expect "TC-059 the TC-055 row of the #256 testcases.md and the TS-CLCHECK-016 row of technical.md select the change's files by the commits whose message names #256, not by the diff against main" "$p"

p=$(unread "$F270")
for place in f_fr019 f_accept; do
  q=$(place_problems "$place" "${!place}" 'changelog.d/256.md' 'Step: patch' '#256')
  [ -z "$q" ] || p+=${p:+$'\n'}$q
  [ -z "${!place}" ] || grep -iF 'commit' <<<"${!place}" | grep -qF '#256' || p+=${p:+$'\n'}"$place does not tie the change's files to the commits naming #256"
  ! grep -qiE 'leaves no|no fragment' <<<"${!place}" || p+=${p:+$'\n'}"$place still says leaves no / no fragment: ${!place}"
done
expect "TC-060 FR-CLCHECK-019 and the #256 acceptance criterion of functional.md name changelog.d/256.md, Step: patch and the commits naming #256, and not 'leaves no' or 'no fragment'" "$p"

# The real TC-055 block of this file, run alone with ROOT set to a repository.
awk '/^# The files of this change: those of the commits of the branch whose message names #256/ {on = 1}
  on {print} on && /^else$/ {other = 1} on && other && /^fi$/ {exit}' "$ROOT/tests/changelog-checks.test.sh" >"$WORK/tc055-block.sh"
{
  printf 'set -uo pipefail\nROOT=$1\nPASS=0 FAILS=0\n'
  declare -f ok ko expect
  cat "$WORK/tc055-block.sh"
  printf '[ "$FAILS" -eq 0 ]\n'
} >"$WORK/tc055-run.sh"
# tc055 <repo>: the TC-055 block run on the repository; OUT is its output, ST its exit status.
tc055() { OUT=$(bash "$WORK/tc055-run.sh" "$1" 2>&1); ST=$?; }
# repo256 <name> (stdout: its path): a repository with a docs commit on main and a branch topic checked out.
repo256() {
  local d=$WORK/tc061-$1
  mkdir -p "$d/docs"
  printf 'base\n' >"$d/docs/a.md"
  git -C "$d" init -q -b main 2>/dev/null || { git -C "$d" init -q && git -C "$d" checkout -q -b main; }
  commit256 "$d" "base"
  git -C "$d" checkout -q -b topic
  printf '%s\n' "$d"
}
commit256() { git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@example.com commit -q -m "$2"; }
# fragment256 <repo> <first line>: changelog.d/256.md with that first line.
fragment256() { mkdir -p "$1/changelog.d" && printf '%s\n\n### Changes\n\n- Regression tests.\n' "$2" >"$1/changelog.d/256.md"; }
OK055='  ok   TC-055 the change of #256 edits only tests/changelog-checks.test.sh, docs/ and its patch fragment changelog.d/256.md (not tests/changelog-guard.sh)'

p=""
grep -qF 'TC-055' "$WORK/tc055-block.sh" || p+="no TC-055 block found in tests/changelog-checks.test.sh"$'\n'
tc055 "$ROOT"
[ "$ST" -eq 0 ] || p+="the TC-055 block exited $ST on this branch:"$'\n'"$OUT"$'\n'
grep -qF -- '  ok   TC-055' <<<"$OUT" || p+="the TC-055 block does not report ok on this branch:"$'\n'"$OUT"
expect "TC-061 the real TC-055 block, run on this branch, reports ok and exits 0" "$p"

d=$(repo256 none)
fragment256 "$d" 'Step: patch'
printf 'x\n' >"$d/docs/b.md"
commit256 "$d" "docs: specification for #270"
tc055 "$d"
p=""
[ "$ST" -eq 0 ] || p+="the TC-055 block exited $ST"$'\n'
grep -qxF -- "$OK055" <<<"$OUT" || p+="it does not report TC-055 as passed:"$'\n'"$OUT"
expect "TC-061 on a branch with no commit naming #256 and changelog.d/256.md starting with Step: patch, the TC-055 block passes" "$p"

d=$(repo256 docs)
fragment256 "$d" 'Step: patch'
mkdir -p "$d/tests"
printf 'x\n' >"$d/docs/b.md"
printf '#!/usr/bin/env bash\n' >"$d/tests/changelog-checks.test.sh"
commit256 "$d" "test: guard regression tests for #256"
tc055 "$d"
p=""
[ "$ST" -eq 0 ] || p+="the TC-055 block exited $ST"$'\n'
grep -qxF -- "$OK055" <<<"$OUT" || p+="it does not report TC-055 as passed:"$'\n'"$OUT"
expect "TC-061 on a branch whose #256 commit edits docs/, tests/changelog-checks.test.sh and changelog.d/256.md (Step: patch), the TC-055 block passes" "$p"

d=$(repo256 minor)
fragment256 "$d" 'Step: minor'
commit256 "$d" "changelog: fragment for #256"
tc055 "$d"
p=""
[ "$ST" -ne 0 ] || p+="the TC-055 block exited 0"$'\n'
grep -qF -- '  FAIL TC-055' <<<"$OUT" || p+="it does not report TC-055 as failed:"$'\n'"$OUT"
expect "TC-061 with changelog.d/256.md starting with Step: minor, the TC-055 block fails" "$p"

d=$(repo256 guard)
mkdir -p "$d/tests"
printf '#!/usr/bin/env bash\n' >"$d/tests/changelog-guard.sh"
commit256 "$d" "fix: the guard (#256)"
tc055 "$d"
p=""
[ "$ST" -ne 0 ] || p+="the TC-055 block exited 0"$'\n'
grep -qF -- 'the change of #256 edits tests/changelog-guard.sh' <<<"$OUT" || p+="it does not name tests/changelog-guard.sh:"$'\n'"$OUT"
expect "TC-061 with a commit naming #256 that edits tests/changelog-guard.sh, the TC-055 block fails naming it" "$p"

# words_270 (stdin: an entry): true when it names the changelog-checks specification and #256.
words_270() { tr '\n' ' ' | grep -iE 'changelog[- ]checks' | grep -iF 'specification' | grep -qE '#256([^0-9]|$)'; }
F270C=$ROOT/changelog.d/270.md
p=""
if [ -f "$F270C" ]; then
  first=""
  IFS= read -r first <"$F270C" || true
  [ "$first" = 'Step: patch' ] || p+="changelog.d/270.md starts with '$first', not 'Step: patch'"$'\n'
  awk '/^### / {on = ($0 == "### Changes"); next} on && /^- /' "$F270C" | words_270 ||
    p+="changelog.d/270.md has no '- ' entry under ### Changes naming the changelog-checks specification and #256"$'\n'
  msg=$(bash "$ROOT/tools/release.sh" check "$F270C" 2>&1) || p+="tools/release.sh check refuses changelog.d/270.md: $msg"$'\n'
else
  released=no
  while IFS= read -r s; do
    ! words_270 <<<"$s" || released=yes
  done < <(awk '/^## / {if (s != "") print s; s = $0; next} {s = s " " $0} END {if (s != "") print s}' "$ROOT/CHANGELOG.md")
  [ "$released" = yes ] ||
    p="changelog.d/270.md does not exist and no release section of CHANGELOG.md names the changelog-checks specification and #256"
fi
expect "TC-062 changelog.d/270.md (or its release section of CHANGELOG.md) is a patch entry under ### Changes naming the changelog-checks specification and #256" "$p"

# The files of the commits of the branch whose message names #270 (none on other branches or once it is merged). The
# tests stage of #270 edits this file; every other file is a document or the fragment.
if git -C "$ROOT" rev-parse --verify -q main >/dev/null 2>&1; then
  changed=$(git -C "$ROOT" log --format= --name-only -E --grep='#270([^0-9]|$)' main..HEAD 2>&1 | sort -u)
  p=$(grep -v -xE 'tests/changelog-checks\.test\.sh|changelog\.d/270\.md|docs/.*|' <<<"$changed" | sed 's/^/the change of #270 edits /')
  expect "TC-063 the commits naming #270 edit only docs/, changelog.d/270.md and the tests of tests/changelog-checks.test.sh (no script)" "$p"
else
  ok "TC-063 skipped: the branch main is not available (shallow clone)"
fi

echo "the fragment of #129 and the technical specification (#217, FR-CLCHECK-008, FR-CLCHECK-012)"
# The TC numbers of this block are those of docs/changes/2026-12-25-0217-*/testcases.md, not the #129 ones above.
FRAG=$ROOT/changelog.d/129.md
TECH=$ROOT/docs/specifications/changelog-checks/technical.md
FUNC=$ROOT/docs/specifications/changelog-checks/functional.md
RELEASING=$ROOT/docs/RELEASING.md
# The daily release turns the fragment into a release section of CHANGELOG.md and deletes it, so once it is gone the
# entry is looked for in any release section (a whole-file search, never the topmost section).
p=""
if [ ! -f "$FRAG" ]; then
  awk '/^## [0-9]+\.[0-9]+\.[0-9]+/ {on = 1; next} /^## / {on = 0} on && /^- /' "$ROOT/CHANGELOG.md" |
    grep -F 'own version' | grep -qF 'topmost' ||
    p="changelog.d/129.md does not exist and no '- ' entry of a release section of CHANGELOG.md names 'own version' and 'topmost'"
else
  [ "$(head -n 1 "$FRAG")" = "Step: patch" ] || p+="its first line is not 'Step: patch': $(head -n 1 "$FRAG")"$'\n'
  grep -qx '### Changes' "$FRAG" || p+="it has no ### Changes heading"$'\n'
  changes=$(awk '/^### / {on = ($0 == "### Changes"); next} on' "$FRAG")
  grep -E '^- ' <<<"$changes" | grep -F 'own version' | grep -qF 'topmost' ||
    p+="no '- ' entry under ### Changes names 'own version' and 'topmost'"$'\n'
  out=$(bash "$ROOT/tools/release.sh" check "$FRAG" 2>&1) || p+="tools/release.sh check failed:"$'\n'"$out"$'\n'
fi
expect "TC-001 (#217) changelog.d/129.md starts with Step: patch, has a ### Changes entry naming own version and topmost, and passes tools/release.sh check, or the release entry made from it names own version and topmost" "$p"

if git -C "$ROOT" rev-parse --verify -q main >/dev/null 2>&1; then
  changed=$(git -C "$ROOT" diff --name-only main...HEAD 2>&1)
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
for f in "$ROOT"/changelog.d/*; do [ "$(basename -- "$f")" != 129.md ] || n=$((n + 1)); done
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

p=""
lines=$(printf '%s\n' "$tier_row" "$doc_section" "$files_rows" "$ts_rows" | grep -E 'core/VERSION|CHANGELOG\.md')
while IFS= read -r line; do
  [ -n "$line" ] || continue
  grep -qiE 'unchanged|leaves|does not' <<<"$line" || p+="a line names CHANGELOG.md or core/VERSION without saying it stays unchanged: $line"$'\n'
  ! grep -qiE 'bump|new section|entry and version' <<<"$line" || p+="a line makes the change edit CHANGELOG.md or core/VERSION: $line"$'\n'
done <<<"$lines"
! awk -F'|' '{f = $2; gsub(/[ `]/, "", f)} f == "CHANGELOG.md" || f == "core/VERSION"' <<<"$files_rows" | grep -q . ||
  p+="the Files to change table has a row for CHANGELOG.md or core/VERSION"$'\n'
expect "TC-006 (#217) where technical.md names CHANGELOG.md or core/VERSION as changelog work, it says the change leaves them unchanged" "$p"

p=""
grep -qF 'changelog.d/129.md' "$TECH" || p+="technical.md does not name changelog.d/129.md"$'\n'
grep -qF 'changelog.d/129.md' "$FUNC" || p+="functional.md does not name changelog.d/129.md"$'\n'
for f in "$TECH" "$FUNC"; do
  grep -nF 'core/VERSION' "$f" | grep -viE 'unchanged|neither|leaves|does not|no `core/VERSION`' |
    sed "s|^|$(basename -- "$f"):|; s|$| (names core/VERSION without leaving it unchanged)|"
  grep -nE '^## [0-9]' "$f" | sed "s|^|$(basename -- "$f"):|; s|$| (a release section written by hand)|"
done >"$WORK/tc007-217.txt"
[ ! -s "$WORK/tc007-217.txt" ] || p+=$(cat "$WORK/tc007-217.txt")$'\n'
grep -qF 'never touches `core/VERSION` or `CHANGELOG.md`' "$RELEASING" ||
  p+="docs/RELEASING.md does not tell that a change never touches core/VERSION or CHANGELOG.md"$'\n'
expect "TC-007 (#217) technical.md and functional.md name changelog.d/129.md, and none of them nor RELEASING.md makes this change edit CHANGELOG.md or core/VERSION" "$p"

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
p=""
grep -qx '== changelog guard' "$WORK/release-1.log" || p+="tests/run.sh did not run the guard (no == changelog guard line)"$'\n'
[ -z "$(guard_section "$WORK/release-1.log")" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/release-1.log")$'\n'
[ "$st1" -eq 0 ] || p+="tests/run.sh exited $st1"
expect "TC-029 with ## 99.0.0 on top of CHANGELOG.md, tests/run.sh exits 0 and its == changelog guard step prints no offending line" "$p"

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

# A small copy again: the guard step of tests/run.sh on a Node check split over two statements (#216).
C=$WORK/two-statement
repo_copy "$C" small
fx "$C/tests/zz-two-statement.test.mjs" <<'EOF'
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m)[1];

test('the entry exists', () => {
  if (!top) throw new Error('no entry');
});
EOF
commit_copy "$C" "a two-statement topmost read"
suite "$C" "$WORK/two-statement-1.log"
st=$?
p=""
[ "$st" -ne 0 ] || p+="tests/run.sh exited 0"$'\n'
grep -qE -- "$(names zz-two-statement.test.mjs:4)" "$WORK/two-statement-1.log" || p+="its output does not name zz-two-statement.test.mjs:4"$'\n'
[ -z "$p" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/two-statement-1.log")
expect "TC-030 a new tests/zz-two-statement.test.mjs, named nowhere in run.sh, whose line 4 splits the changelog text of line 3 by position: tests/run.sh fails naming zz-two-statement.test.mjs:4" "$p"
fx "$C/tests/zz-two-statement.test.mjs" <<'EOF'
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');
const top = text.split(/^## /m).find((s) => /^0\.11\.2( |\n)/.test(s));

test('the entry exists', () => {
  if (!top) throw new Error('no entry');
});
EOF
commit_copy "$C" "the read of its own version"
suite "$C" "$WORK/two-statement-2.log"
st=$?
p=""
grep -qx '== changelog guard' "$WORK/two-statement-2.log" || p+="tests/run.sh did not run the guard (no == changelog guard line)"$'\n'
[ -z "$(guard_section "$WORK/two-statement-2.log")" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/two-statement-2.log")$'\n'
[ "$st" -eq 0 ] || p+=$(printf 'tests/run.sh exited %s:\n' "$st"; failures "$WORK/two-statement-2.log")
expect "TC-030 once line 4 selects ## 0.11.2 by its heading, the guard prints nothing and tests/run.sh exits 0" "$p"

# #255: the copy with ## 99.0.0 on top above, whose suite holds the stronger guard and this file's #255 fixtures.
p=""
grep -qx '== changelog guard' "$WORK/release-1.log" || p+="tests/run.sh did not run the guard (no == changelog guard line)"$'\n'
[ -z "$(guard_section "$WORK/release-1.log")" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/release-1.log")$'\n'
[ "$st1" -eq 0 ] || p+=$(printf 'tests/run.sh exited %s:\n' "$st1"; failures "$WORK/release-1.log")
expect "TC-046 with ## 99.0.0 on top of CHANGELOG.md, the whole offline suite exits 0 and its == changelog guard step prints no offending line" "$p"

# A small copy: the guard step of tests/run.sh on a Node fixture changelog in a wrapped temporary directory (#255).
C=$WORK/tmp-fixture
repo_copy "$C" small
fx "$C/tests/zz-fixture.test.mjs" <<'EOF'
import { mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
const dir = realpathSync(mkdtempSync(join(tmpdir(), 'x-'))); writeFileSync(join(dir, 'CHANGELOG.md'), '# Changelog\n\n## 2.0.0\n\nNew.\n');
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
import { join } from 'node:path';
import { test } from 'node:test';
rmSync(dir, { recursive: true, force: true });

test('the fixture changelog has a section', () => {
  if (!top.startsWith('2.0.0')) throw new Error('no section');
});
EOF
commit_copy "$C" "a fixture changelog in a temporary directory"
suite "$C" "$WORK/tmp-fixture-1.log"
st=$?
p=""
grep -qx '== changelog guard' "$WORK/tmp-fixture-1.log" || p+="tests/run.sh did not run the guard (no == changelog guard line)"$'\n'
[ -z "$(guard_section "$WORK/tmp-fixture-1.log")" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/tmp-fixture-1.log")$'\n'
[ "$st" -eq 0 ] || p+=$(printf 'tests/run.sh exited %s:\n' "$st"; failures "$WORK/tmp-fixture-1.log")
expect "TC-047 a new tests/zz-fixture.test.mjs, named nowhere in run.sh, splitting on line 5 a changelog read from realpathSync(mkdtempSync(...)): the guard prints nothing and tests/run.sh exits 0" "$p"
fx "$C/tests/zz-fixture.test.mjs" <<'EOF'
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const dir = process.cwd();
const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');
const top = text.split(/^## /m)[1];
import { test } from 'node:test';

test('the changelog has a section', () => {
  if (!top) throw new Error('no section');
});
EOF
commit_copy "$C" "a repository changelog read"
suite "$C" "$WORK/tmp-fixture-2.log"
st=$?
p=""
[ "$st" -ne 0 ] || p+="tests/run.sh exited 0"$'\n'
grep -qE -- "$(names zz-fixture.test.mjs:5)" "$WORK/tmp-fixture-2.log" || p+="its output does not name zz-fixture.test.mjs:5"$'\n'
[ -z "$p" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/tmp-fixture-2.log")
expect "TC-047 with line 3 changed to const dir = process.cwd(), tests/run.sh fails naming zz-fixture.test.mjs:5" "$p"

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

# #270: the copy with ## 99.0.0 on top above holds this branch's documents and the #270 cases of this file.
p=$(release_suite "$st1" "$WORK/release-1.log")
grep -qx '== changelog guard' "$WORK/release-1.log" || p+=${p:+$'\n'}"tests/run.sh did not run the guard (no == changelog guard line)"
expect "TC-064 with the documents of #270, the whole offline suite on a copy of the repository exits 0 and runs its changelog guard step" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
