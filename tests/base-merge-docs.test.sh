#!/usr/bin/env bash
# #197 (FR-BASEMERGE-011, TS-BASEMERGE-006): the documentation of the merge of the base branch after the TDD red commit.
# core/docs/WORKFLOW.md says where the base branch is merged and that a conflict of additions only in a locked test file
# is resolved by keeping both sides, the change's lines first; the merge-conflict row of docs/OPERATING.md says the
# owner is asked about a locked test file only when a side changed existing test lines; a changelog entry says it.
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

echo "core/docs/WORKFLOW.md (FR-BASEMERGE-011)"
WF=$(paragraphs <core/docs/WORKFLOW.md)
p=""
[ -n "$(all_of 'merg' 'base branch' 'before (the agent|the tests|writing the tests)|tests stage' <<<"$WF")" ] ||
  p+="WORKFLOW.md does not say that the base branch is merged before the tests stage"$'\n'
[ -n "$(all_of 'merg' 'base branch' 'implementation round|each round|before (each|every) (implementation|round)' <<<"$WF")" ] ||
  p+="WORKFLOW.md does not say that the base branch is merged before each implementation round"$'\n'
[ -n "$(all_of 'both sides' 'locked|test file' 'add(ed|ition)' <<<"$WF")" ] ||
  p+="no paragraph of WORKFLOW.md says that a conflict of additions in a locked test file is resolved by keeping both sides"$'\n'
[ -n "$(all_of 'both sides' "change'?s lines (first|then|before|followed)" <<<"$WF")" ] ||
  p+="no paragraph of WORKFLOW.md says that the change's lines come first when both sides are kept"$'\n'
expect "TC-022 WORKFLOW.md says where the base branch is merged and that additions-only conflicts in locked test files keep both sides, the change's lines first" "$p"

echo "docs/OPERATING.md, the merge-conflict row (FR-BASEMERGE-011)"
ROW=$(paragraphs <docs/OPERATING.md | grep -E '^[[:space:]]*\|' | grep -F 'merge-conflict')
p=""
[ -n "$ROW" ] || p+="docs/OPERATING.md has no table row with merge-conflict"$'\n'
[ -n "$(all_of 'locked|test file' 'changed existing test lines|existing test lines' <<<"$ROW")" ] ||
  p+="the merge-conflict row does not say that the owner is asked about a locked test file only when a side changed existing test lines: $ROW"$'\n'
expect "TC-023 the merge-conflict row of OPERATING.md asks the owner about a locked test file only when a side changed existing test lines" "$p"

echo "the changelog entry (FR-BASEMERGE-011)"
# The entry is a changelog.d/ fragment until the daily release moves it into CHANGELOG.md: both are read, found by text.
SENTENCE="A conflict in a locked test file where the change and the base branch only added lines is resolved by keeping both sides, instead of stopping the run."
p=""
# Read whole before the search: grep -q at the end of a pipe exits at its match, and pipefail fails the writer it cuts (#230).
text=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qF -- "$SENTENCE" <<<"$text" ||
  p="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"
expect "TC-024 the changelog entry says that a conflict of additions in a locked test file keeps both sides instead of stopping the run" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
