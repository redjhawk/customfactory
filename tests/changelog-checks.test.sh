#!/usr/bin/env bash
# Changelog checks read the section of their own version (#129, FR-CLCHECK-001 to FR-CLCHECK-008): the topmost-section
# guard (tests/changelog-guard.sh) on fixture test folders, the guard on the repository's own tests, #76's check on
# changelogs with newer sections on top, and the offline suite (tests/run.sh) on copies of the repository. #216
# (FR-CLCHECK-009, FR-CLCHECK-010): a Node check that reads CHANGELOG.md into a variable and splits it on a later line.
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

echo "a Node topmost read split over two statements (#216, FR-CLCHECK-009)"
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

echo "the known limit and the changelog entry of #216 (FR-CLCHECK-010)"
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

echo "the offline suite on a copy of the repository (FR-CLCHECK-003, FR-CLCHECK-004)"
# repo_copy <dir> [small]: the tracked and new files of the factory, as a release ships them (no .git, no evaluation
# results, no placeholder device of a sandbox), committed on main of a new repository, since some tests list its files
# with git. A small copy holds no test file of the repository but one placeholder that passes per step (shell and
# node): its tests/run.sh takes seconds, and only its guard steps can fail it.
repo_copy() {
  mkdir -p "$1"
  git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do
      [ -f "$ROOT/$f" ] || continue
      [ "${2:-}" != small ] || case $f in tests/*.test.sh | tests/*.test.mjs) continue ;; esac
      printf '%s\0' "$f"
    done |
    tar -C "$ROOT" --null -T - -cf - | tar -C "$1" -xf -
  [ "${2:-}" = small ] || return 0
  printf '#!/usr/bin/env bash\necho "  ok   a placeholder"\n' >"$1/tests/zz-ok.test.sh"
  printf "import { test } from 'node:test';\ntest('a placeholder', () => {});\n" >"$1/tests/zz-ok.test.mjs"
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

C=$WORK/release
repo_copy "$C"
on_top "$C/CHANGELOG.md" '## 99.0.0 — 2099-01-01' 'Nothing else.' >"$WORK/cl.md" && mv "$WORK/cl.md" "$C/CHANGELOG.md"
commit_copy "$C" "release 99.0.0"
suite "$C" "$WORK/release-1.log"
st=$?
p=""
[ "$st" -eq 0 ] || p=$(printf 'tests/run.sh exited %s:\n' "$st"; failures "$WORK/release-1.log")
expect "TC-010 with a new section ## 99.0.0 on top of CHANGELOG.md and no test edited, tests/run.sh exits 0" "$p"
p=""
grep -qx '== changelog guard' "$WORK/release-1.log" || p+="tests/run.sh did not run the guard (no == changelog guard line)"$'\n'
[ -z "$(guard_section "$WORK/release-1.log")" ] || p+=$(printf 'the guard printed:\n'; guard_section "$WORK/release-1.log")$'\n'
[ "$st" -eq 0 ] || p+="tests/run.sh exited $st"
expect "TC-029 with ## 99.0.0 on top of CHANGELOG.md, tests/run.sh exits 0 and its == changelog guard step prints no offending line" "$p"
on_top "$C/CHANGELOG.md" '## 99.1.0 — 2099-02-01' 'Nothing either.' >"$WORK/cl.md" && mv "$WORK/cl.md" "$C/CHANGELOG.md"
commit_copy "$C" "release 99.1.0"
suite "$C" "$WORK/release-2.log"
st=$?
p=""
[ "$st" -eq 0 ] || p=$(printf 'tests/run.sh exited %s:\n' "$st"; failures "$WORK/release-2.log")
expect "TC-010 with a second section ## 99.1.0 on top as well, tests/run.sh still exits 0" "$p"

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

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
