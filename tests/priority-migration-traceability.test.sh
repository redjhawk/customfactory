#!/usr/bin/env bash
# #176 (FR-PRIOMIG-021, TS-PRIOMIG-011): in docs/specifications/priority-migration/technical.md, the entry TS-PRIOMIG-011
# traces to FR-PRIOMIG-021 (the recognition of an earlier AI request, #158), not to FR-PRIOMIG-019 (the UPDATING.md note
# of #157). Static checks of the Markdown file; entries are found by their TS ID, never by line number. Offline.
set -uo pipefail
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# ts_lines <file> <TS ID>: the entries of that technical ID (lines that start with "- **<ID>**").
ts_lines() { grep -E -- "^- \*\*$2\*\*" "$1"; }

# ---- the checks, each on a technical.md given as a file (so that they can be tried on planted copies) ----
traces_to_021() { # TC-001
  local lines count
  lines=$(ts_lines "$1" 'TS-PRIOMIG-011')
  count=$(grep -c . <<<"$lines")
  [ "$count" -eq 1 ] || echo "$1 has $count entries TS-PRIOMIG-011, expected exactly one"
  [ -z "$lines" ] || grep -qE 'FR-PRIOMIG-021, FR-PRIOMIG-009\.[[:space:]]*$' <<<"$lines" ||
    echo "the TS-PRIOMIG-011 entry does not end with \"FR-PRIOMIG-021, FR-PRIOMIG-009.\": $lines"
}
not_019() { # TC-002
  local lines
  lines=$(ts_lines "$1" 'TS-PRIOMIG-011')
  [ -n "$lines" ] || { echo "$1 has no entry TS-PRIOMIG-011"; return; }
  ! grep -qF 'FR-PRIOMIG-019' <<<"$lines" || echo "the TS-PRIOMIG-011 entry still lists FR-PRIOMIG-019: $lines"
}
only_011_covers_021() { # TC-003
  local covering ids
  covering=$(grep -E -- '^- \*\*TS-' "$1" | grep -E 'FR-PRIOMIG-021([^0-9]|$)')
  ids=$(sed -E 's/^- \*\*(TS-[A-Z]+-[0-9]+)\*\*.*/\1/' <<<"$covering" | sed '/^$/d')
  [ "$ids" = 'TS-PRIOMIG-011' ] ||
    echo "the TS entries that list FR-PRIOMIG-021 are [${ids//$'\n'/, }], expected exactly TS-PRIOMIG-011"
  grep -qxF '### Recognising an earlier AI request (#158, FR-PRIOMIG-021)' "$1" ||
    echo "$1 no longer has the heading \"### Recognising an earlier AI request (#158, FR-PRIOMIG-021)\""
}

TECH=docs/specifications/priority-migration/technical.md

# Planted copies: the file as it was before #176 (TS-PRIOMIG-011 traced to FR-PRIOMIG-019), and other wrong forms.
OLD_LINE='- **TS-PRIOMIG-011** (`holder()` recognises an AI request by its creation text as well as `Work: #<n>`; exact number boundary): FR-PRIOMIG-019, FR-PRIOMIG-009.'
GOOD_LINE='- **TS-PRIOMIG-011** (`holder()` recognises an AI request by its creation text as well as `Work: #<n>`; exact number boundary): FR-PRIOMIG-021, FR-PRIOMIG-009.'
HEADING='### Recognising an earlier AI request (#158, FR-PRIOMIG-021)'
OTHER='- **TS-PRIOMIG-009** (UPDATING.md note): FR-PRIOMIG-019, FR-PRIOMIG-020.'
planted() { # planted <name> <line>...: a planted technical.md; prints its path
  local name=$1
  shift
  printf '%s\n' '# Technical' '' "$HEADING" '' "$@" >"$TMP/$name.md"
  echo "$TMP/$name.md"
}
GOOD=$(planted good "$OTHER" "$GOOD_LINE")
OLD=$(planted old "$OTHER" "$OLD_LINE")
BOTH=$(planted both "$OTHER" '- **TS-PRIOMIG-011** (x): FR-PRIOMIG-019, FR-PRIOMIG-021, FR-PRIOMIG-009.')
TWICE=$(planted twice "$OTHER" "$GOOD_LINE" "$GOOD_LINE")
SECOND=$(planted second "$OTHER" "$GOOD_LINE" '- **TS-PRIOMIG-099** (x): FR-PRIOMIG-021.')
NOHEAD=$(planted nohead "$OTHER" "$GOOD_LINE")
printf '%s\n' '# Technical' '' "$OTHER" "$GOOD_LINE" >"$NOHEAD"

echo "docs/specifications/priority-migration/technical.md, TS-PRIOMIG-011 (FR-PRIOMIG-021)"
expect "TC-001 the TS-PRIOMIG-011 entry, found by its ID, ends with \"FR-PRIOMIG-021, FR-PRIOMIG-009.\" and is the only one" "$(traces_to_021 "$TECH")"
p=""
[ -z "$(traces_to_021 "$GOOD")" ] || p+="the check refuses the corrected entry"$'\n'
[ -n "$(traces_to_021 "$OLD")" ] || p+="the check accepts the entry that traces to FR-PRIOMIG-019"$'\n'
[ -n "$(traces_to_021 "$TWICE")" ] || p+="the check accepts two TS-PRIOMIG-011 entries"$'\n'
expect "TC-001 the check refuses the former entry and a duplicated one" "$p"

expect "TC-002 the TS-PRIOMIG-011 entry does not list FR-PRIOMIG-019" "$(not_019 "$TECH")"
p=""
[ -z "$(not_019 "$GOOD")" ] || p+="the check refuses the corrected entry while TS-PRIOMIG-009 lists FR-PRIOMIG-019"$'\n'
[ -n "$(not_019 "$OLD")" ] || p+="the check accepts the entry that traces to FR-PRIOMIG-019"$'\n'
[ -n "$(not_019 "$BOTH")" ] || p+="the check accepts an entry that lists FR-PRIOMIG-019 next to FR-PRIOMIG-021"$'\n'
expect "TC-002 the check refuses an entry that still lists FR-PRIOMIG-019" "$p"

expect "TC-003 exactly one TS entry, TS-PRIOMIG-011, lists FR-PRIOMIG-021, and the recognition heading names FR-PRIOMIG-021" "$(only_011_covers_021 "$TECH")"
p=""
[ -z "$(only_011_covers_021 "$GOOD")" ] || p+="the check refuses the corrected file"$'\n'
[ -n "$(only_011_covers_021 "$OLD")" ] || p+="the check accepts a file where no TS entry lists FR-PRIOMIG-021"$'\n'
[ -n "$(only_011_covers_021 "$SECOND")" ] || p+="the check accepts a second TS entry that lists FR-PRIOMIG-021"$'\n'
[ -n "$(only_011_covers_021 "$NOHEAD")" ] || p+="the check accepts a file without the recognition heading"$'\n'
expect "TC-003 the check refuses no covering entry, a second covering entry, and a missing heading" "$p"

# The behaviour of FR-PRIOMIG-021 is unchanged by #176 and stays proved by the cases of #158 (TC-102 to TC-109) in
# tests/priority-migration.test.sh. Guard that those tests are still there, so the corrected trace points at proved behaviour.
p=""
for tc in TC-102 TC-103 TC-104 TC-105 TC-106 TC-107 TC-108 TC-109; do
  grep -qE "expect \"$tc " tests/priority-migration.test.sh || p+="tests/priority-migration.test.sh has no test for $tc"$'\n'
done
expect "TC-102 to TC-109 the existing tests of FR-PRIOMIG-021 (#158) are still in tests/priority-migration.test.sh" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
