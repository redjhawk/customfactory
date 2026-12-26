#!/usr/bin/env bash
# #108 (FR-MERGEUPDATE-018, TS-MERGEUPDATE-009): the documentation of the update of a ready pull request at the merge
# stage. core/docs/WORKFLOW.md describes the branch update in the merge stage row and its gate, lists merge-conflict
# among the stops of the merge stage and says in the supervisor section that merge-conflict is not relaunched;
# docs/OPERATING.md says what the owner still resolves by hand; a changelog entry says it.
# #225 (FR-MERGEUPDATE-019, TC-029): the changelog sentence and step 2 of the technical specification.
# Static checks by key phrases. Offline.
set -uo pipefail
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=${2%$'\n'}; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }

# paragraphs (stdin: markdown): one line per paragraph, list item or table row, without code blocks, headings,
# backticks and bold.
paragraphs() {
  awk '
    function flush() { if (buf != "") print buf; buf = "" }
    /^[[:space:]]*```/ {flush(); code = !code; next}
    code {next}
    /^[[:space:]]*$/ {flush(); next}
    /^#/ {flush(); next}
    /^[[:space:]]*([-*]|[0-9]+\.)[[:space:]]/ {flush()}
    /^[[:space:]]*\|/ {flush(); print; next}
    {buf = (buf == "" ? $0 : buf " " $0)}
    END {flush()}' | sed -E "s/\`//g; s/\*\*//g; s/’/'/g"
}
# all_of <regex>... (stdin: lines): the lines that match every regex, case-insensitively.
all_of() {
  local lines r
  lines=$(cat)
  for r in "$@"; do lines=$(grep -iE -- "$r" <<<"$lines"); done
  printf '%s' "$lines"
}
# section <heading> (stdin: markdown): the lines of the level-2 section with that heading, up to the next one.
section() { awk -v h="## $1" '$0 == h {p = 1; next} /^## / {p = 0} p'; }

echo "core/docs/WORKFLOW.md (FR-MERGEUPDATE-018)"
WF=$(paragraphs <core/docs/WORKFLOW.md)
ROW=$(grep -E '^[[:space:]]*\|[[:space:]]*[0-9]+[[:space:]]*\|[[:space:]]*merge[[:space:]]*\|' <<<"$WF")
p=""
[ -n "$ROW" ] || p+="WORKFLOW.md has no row for the merge stage in its table of stages"$'\n'
[ -n "$(all_of 'updat' 'base branch' <<<"$ROW")" ] ||
  p+="the merge stage row does not describe the update of the branch from the base branch: $ROW"$'\n'
[ -n "$(all_of 'suite' 'checks' <<<"$ROW")" ] ||
  p+="the merge stage row does not give the gate of the update (the whole suite and the checks of the updated head): $ROW"$'\n'
expect "TC-022 the merge stage row of WORKFLOW.md describes the branch update and its gate (suite and checks of the updated head)" "$p"

p=""
[ -n "$(all_of 'merge-conflict' 'merge stage|^[[:space:]]*\|[[:space:]]*[0-9]+[[:space:]]*\|[[:space:]]*merge[[:space:]]*\|' <<<"$WF")" ] ||
  p+="no paragraph or row of WORKFLOW.md lists merge-conflict among the stops of the merge stage"$'\n'
! grep -qiE 'merge stage of #108 once it exists' <<<"$WF" ||
  p+="WORKFLOW.md still says that the merge stage merges the base branch only once #108 exists"$'\n'
expect "TC-022 WORKFLOW.md lists merge-conflict among the stops of the merge stage" "$p"

SUP=$(section 'Supervisor and repair' <core/docs/WORKFLOW.md | paragraphs)
p=""
[ -n "$SUP" ] || p+="WORKFLOW.md has no section 'Supervisor and repair'"$'\n'
[ -n "$(all_of 'merge-conflict' '(not|never|no)[^.]*(relaunch|resum|retr)' <<<"$SUP")" ] ||
  p+="the supervisor section does not say that a merge-conflict stop is not relaunched"$'\n'
expect "TC-022 the supervisor section of WORKFLOW.md says that merge-conflict is not relaunched" "$p"

echo "docs/OPERATING.md (FR-MERGEUPDATE-018)"
OP=$(paragraphs <docs/OPERATING.md)
MC=$(grep -E '^[[:space:]]*\|' <<<"$OP" | grep -F 'merge-conflict')
MF=$(grep -E '^[[:space:]]*\|' <<<"$OP" | grep -F 'merge-failed')
p=""
[ -n "$MC" ] || p+="docs/OPERATING.md has no table row with merge-conflict"$'\n'
[ -n "$(all_of 'merge stage' <<<"$MC")" ] || p+="the merge-conflict row does not say it also stops the merge stage: $MC"$'\n'
[ -n "$(all_of 'third|2 conflict|two conflict' <<<"$MC")" ] || p+="the merge-conflict row does not name a third conflict: $MC"$'\n'
[ -n "$(all_of 'locked test' <<<"$MC")" ] || p+="the merge-conflict row does not name a locked test changed by a side: $MC"$'\n'
[ -n "$(all_of 'sensitive file' <<<"$MC")" ] || p+="the merge-conflict row does not name a sensitive file: $MC"$'\n'
[ -n "$(all_of 'markers' <<<"$MC")" ] || p+="the merge-conflict row does not name markers left: $MC"$'\n'
[ -n "$(all_of 'branch protection' <<<"$MF")" ] || p+="the merge-failed row does not name branch protection: $MF"$'\n'
expect "TC-023 OPERATING.md leaves a third conflict, a locked test, a sensitive file, markers left and branch protection to the owner" "$p"

p=""
[ -n "$MF" ] || p+="docs/OPERATING.md has no table row with merge-failed"$'\n'
! grep -qiE 'a conflict' <<<"$MF" || p+="the merge-failed row still gives a conflict as a cause: $MF"$'\n'
expect "TC-023 the merge-failed row of OPERATING.md no longer gives a conflict as a cause" "$p"

echo "the changelog entry (FR-MERGEUPDATE-018)"
# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE='A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`.'
p=""
# Read whole into a variable, never piped into grep -q: grep -q exits at a match near the top of a long
# CHANGELOG.md, the writer dies of SIGPIPE and pipefail fails the check although the text is there (#230).
# awk 1 ends each file with a newline, so a fragment's last line never fuses with the next file's first.
changelog=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qF -- "$SENTENCE" <<<"$changelog" ||
  p="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"
expect "TC-024 the changelog entry says that a ready pull request whose base moved is updated, resolved and checked again" "$p"

echo "one review round after a suite failure that follows an update (FR-MERGEUPDATE-019, #225)"
SENTENCE225='After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two.'
p=""
# The fragment is one sentence on its own line (a list item once the release moves it into CHANGELOG.md).
normalised=$(sed -E 's/^[[:space:]]*[-*][[:space:]]+//; s/[[:space:]]+$//' <<<"$changelog")
grep -qxF -- "$SENTENCE225" <<<"$normalised" ||
  p="neither CHANGELOG.md nor a changelog.d/ fragment holds, as a line of its own: $SENTENCE225"
expect "TC-029 the changelog entry says that a conflicted update whose suite fails gets one review round, not two" "$p"

TECH=$(paragraphs <docs/specifications/merge-update/technical.md)
p=""
[ -n "$(all_of '^2\. ' 'update_suite_pending' 'first review round after the update satisfies the requirement' 'whatever sent the change to it' <<<"$TECH")" ] ||
  p="step 2 of the merge stage in technical.md does not say that the first review round after the update satisfies the requirement, whatever sent the change to it"
expect "TC-029 the technical specification's step on the review after the update states the rule" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
