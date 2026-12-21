#!/usr/bin/env bash
# #184 (FR-PRIOMIG-024, TS-PRIOMIG-014): in docs/specifications/priority-migration/functional.md, the exclusion of the
# repository's label definitions agrees with the removal of ai-dev from pull requests (FR-PRIOMIG-007), and
# FR-PRIOMIG-024 states it as a requirement. Static checks of the Markdown file: the bullet and the requirement are found
# by their lead words, never by line number, and each check is tried on planted copies. Offline.
# TC-004 and TC-005 (the migration deletes no label definition; priority labels leave issues only) are in
# tests/priority-migration.test.sh, under "#184".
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

FUNC=docs/specifications/priority-migration/functional.md

# ---- reading the text ----
# section_of <file> <heading>: the lines of the section "## <heading>", up to the next "## " heading, without backticks.
section_of() { awk -v h="## $2" '/^## / {on = ($0 == h)} on' "$1" | sed 's/`//g'; }
# subsection_of <file> <heading>: the same for a "### <heading>" section.
subsection_of() { sed 's/`//g' "$1" | awk -v h="### $2" '/^##/ {on = ($0 == h)} on'; }
# definitions_bullets <file>: the bullets of Exclusions that start with "The repository's label definitions:".
definitions_bullets() { section_of "$1" Exclusions | grep -E "^- The repository's label definitions:"; }
# requirement <file> <ID>: the lines that define that requirement, without backticks.
requirement() { grep -E -- "^- \*\*$2\*\*:" "$1" | sed 's/`//g'; }
count() { if [ -z "$1" ]; then echo 0; else grep -c . <<<"$1"; fi; }

# ---- the checks, each on a functional.md given as a file (so that they can be tried on planted copies) ----
definitions_bullet_problems() { # TC-001
  local b n l
  b=$(definitions_bullets "$1")
  n=$(count "$b")
  [ "$n" -eq 1 ] || { echo "Exclusions has $n bullets starting \"The repository's label definitions:\", expected exactly one"; return; }
  for l in ai-dev priority:high priority:low; do
    grep -qE -- "(^|[^a-z:-])$l([^a-z:-]|$)" <<<"$b" || echo "the label-definitions bullet does not name $l: $b"
  done
  grep -qE 'are not deleted' <<<"$b" || echo "the label-definitions bullet does not say the definitions are not deleted: $b"
  grep -qE '(only removed|removed only) from issues' <<<"$b" ||
    echo "the label-definitions bullet does not say the labels are removed only from issues: $b"
  grep -qF 'and, for ai-dev, from pull requests' <<<"$b" ||
    echo "the label-definitions bullet does not say \"and, for ai-dev, from pull requests\": $b"
  grep -qE 'FR-PRIOMIG-007([^0-9]|$)' <<<"$b" || echo "the label-definitions bullet does not refer to FR-PRIOMIG-007: $b"
}
requirement_024_problems() { # TC-002
  local r n
  r=$(requirement "$1" FR-PRIOMIG-024)
  n=$(count "$r")
  [ "$n" -eq 1 ] || { echo "$1 defines FR-PRIOMIG-024 $n times, expected exactly once"; return; }
  grep -qE 'ai-dev, priority:high and priority:low are still defined' <<<"$r" ||
    echo "FR-PRIOMIG-024 does not say that ai-dev, priority:high and priority:low are still defined: $r"
  grep -qE 'deletes no label definition' <<<"$r" || echo "FR-PRIOMIG-024 does not say the migration deletes no label definition: $r"
  grep -qE 'priority:high and priority:low only from issues \(FR-PRIOMIG-002 to FR-PRIOMIG-005\)' <<<"$r" ||
    echo "FR-PRIOMIG-024 does not say priority:high and priority:low are removed only from issues (FR-PRIOMIG-002 to FR-PRIOMIG-005): $r"
  grep -qE 'ai-dev from issues and pull requests \(FR-PRIOMIG-007\)' <<<"$r" ||
    echo "FR-PRIOMIG-024 does not say ai-dev is removed from issues and pull requests (FR-PRIOMIG-007): $r"
}
ids_kept_problems() { # TC-002: no ID defined twice, and FR-PRIOMIG-001 to FR-PRIOMIG-023 keep their numbers
  local i id
  grep -oE '^- \*\*FR-PRIOMIG-[0-9]+\*\*' "$1" | sort | uniq -d | sed 's/^/defined more than once: /'
  for i in $(seq 1 23); do
    id=$(printf 'FR-PRIOMIG-%03d' "$i")
    grep -qE -- "^- \*\*$id\*\*:" "$1" || echo "$id is no longer defined"
  done
}
ai_dev_agreement_problems() { # TC-003
  local all scope ex section
  all=$(sed 's/`//g' "$1")
  grep -nE 'ai-dev' <<<"$all" | grep -E '(only removed|removed only) from issues|from issues only' | grep -vE 'pull requests?' |
    sed 's/^/a line says ai-dev is removed only from issues: /'
  scope=$(section_of "$1" Scope)
  grep -qE 'ai-dev.*from issues and pull requests' <<<"$scope" ||
    echo "the Scope does not say ai-dev is removed from issues and pull requests"
  ex=$(section_of "$1" Exclusions)
  grep -qE '^- Pull requests: only the ai-dev label is removed' <<<"$ex" ||
    echo "the Exclusions no longer say that only the ai-dev label is removed from pull requests"
  section=$(subsection_of "$1" 'The ai-dev label')
  grep -qE 'removed from every issue and every pull request' <<<"$section" ||
    echo "the ai-dev section does not say it is removed from every issue and every pull request"
  grep -qF 'and, for ai-dev, from pull requests' <<<"$(definitions_bullets "$1")" ||
    echo "the label-definitions bullet does not say ai-dev is also removed from pull requests"
}
planted() { # planted <name> <sed script>: a copy of functional.md edited by the script; prints its path
  sed -E "$2" "$FUNC" >"$TMP/$1.md"
  echo "$TMP/$1.md"
}
OLD_BULLET="s/^- The repository's label definitions:.*/- The repository's label definitions: \`ai-dev\`, \`priority:high\` and \`priority:low\` are not deleted from the repository; only removed from issues./"
OLD_LABELS_ONLY="s/^- The repository's label definitions:.*/- The repository's label definitions: \`ai-dev\`, \`priority:high\` and \`priority:low\` are not deleted from the repository; the labels are only removed from issues./"
NO_LOW="/^- The repository's label definitions:/s/, \`priority:high\` and \`priority:low\`/ and \`priority:high\`/"
TWICE="/^- The repository's label definitions:/p"
CONTRADICTION="/^- The \`ai-dev\` label is removed from every issue/a - The \`ai-dev\` label is removed only from issues."
REQ_TWICE="/^- \*\*FR-PRIOMIG-024\*\*:/p"
REQ_ISSUES_ONLY="/^- \*\*FR-PRIOMIG-024\*\*:/s/and \`ai-dev\` from issues and pull requests/and \`ai-dev\` from issues/"
RENUMBERED="s/^- \*\*FR-PRIOMIG-023\*\*:/- **FR-PRIOMIG-025**:/"

echo "docs/specifications/priority-migration/functional.md, label-definitions exclusion (#184, FR-PRIOMIG-024)"
expect "TC-001 exactly one Exclusions bullet starts \"The repository's label definitions:\"; it names the three labels as not deleted and removed only from issues and, for ai-dev, from pull requests (FR-PRIOMIG-007)" \
  "$(definitions_bullet_problems "$FUNC")"
p=""
[ -n "$(definitions_bullet_problems "$(planted old "$OLD_BULLET")")" ] || p+="the check accepts the old wording \"only removed from issues\""$'\n'
grep -qF 'and, for ai-dev, from pull requests' <<<"$(definitions_bullet_problems "$(planted old-labels "$OLD_LABELS_ONLY")")" ||
  p+="the check accepts \"the labels are only removed from issues\" without the pull request clause"$'\n'
grep -qF 'does not name priority:low' <<<"$(definitions_bullet_problems "$(planted no-low "$NO_LOW")")" ||
  p+="the check accepts a bullet that does not name priority:low"$'\n'
grep -qF 'expected exactly one' <<<"$(definitions_bullet_problems "$(planted twice "$TWICE")")" ||
  p+="the check accepts two label-definitions bullets"$'\n'
expect "TC-001 the check refuses the old wording, a bullet missing a label name, and a duplicated bullet" "$p"

expect "TC-002 exactly one line defines FR-PRIOMIG-024: the three labels still defined, priority labels removed only from issues (FR-PRIOMIG-002 to FR-PRIOMIG-005), ai-dev from issues and pull requests (FR-PRIOMIG-007)" \
  "$(requirement_024_problems "$FUNC")"
expect "TC-002 no FR-PRIOMIG ID is defined twice and FR-PRIOMIG-001 to FR-PRIOMIG-023 keep their numbers" "$(ids_kept_problems "$FUNC")"
p=""
grep -qF 'expected exactly once' <<<"$(requirement_024_problems "$(planted req-twice "$REQ_TWICE")")" ||
  p+="the check accepts FR-PRIOMIG-024 defined twice"$'\n'
grep -qF 'ai-dev is removed from issues and pull requests' <<<"$(requirement_024_problems "$(planted req-issues "$REQ_ISSUES_ONLY")")" ||
  p+="the check accepts FR-PRIOMIG-024 removing ai-dev from issues only"$'\n'
grep -qF 'FR-PRIOMIG-023 is no longer defined' <<<"$(ids_kept_problems "$(planted renumbered "$RENUMBERED")")" ||
  p+="the check accepts FR-PRIOMIG-023 renumbered"$'\n'
grep -qF 'defined more than once' <<<"$(ids_kept_problems "$(planted req-twice2 "$REQ_TWICE")")" ||
  p+="the check accepts an ID defined twice"$'\n'
expect "TC-002 the check refuses a duplicated FR-PRIOMIG-024, one without pull requests, and a renumbered or duplicated ID" "$p"

expect "TC-003 no line says ai-dev is removed only from issues; Scope, Exclusions, the ai-dev section and the label-definitions bullet agree on issues and pull requests" \
  "$(ai_dev_agreement_problems "$FUNC")"
p=""
grep -qF 'removed only from issues.' <<<"$(ai_dev_agreement_problems "$(planted contradiction "$CONTRADICTION")")" ||
  p+="the check accepts a planted line saying ai-dev is removed only from issues"$'\n'
grep -qF 'a line says ai-dev is removed only from issues' <<<"$(ai_dev_agreement_problems "$(planted old3 "$OLD_BULLET")")" ||
  p+="the check accepts the old label-definitions bullet"$'\n'
expect "TC-003 the check refuses a planted contradictory line and the old label-definitions bullet" "$p"

# ---- TC-006: the documentation and traceability checks of #156, #157 and #176 still pass ----
for t in tests/priority-migration-docs.test.sh tests/priority-migration-traceability.test.sh; do
  p=""
  out=$(bash "$t" </dev/null 2>&1) || p=$(printf '%s fails:\n%s\n' "$t" "$(grep -F 'FAIL' <<<"$out")")
  expect "TC-006 $t still passes" "$p"
done

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
