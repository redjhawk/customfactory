#!/usr/bin/env bash
# The documentation of the log fetch retries of a failed check (#180, FR-CHECKS-022): the owner's section of
# docs/OPERATING.md on a check the factory could not read, and the merge stage row of core/docs/WORKFLOW.md. Offline.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }

# The section "A check the factory could not read", from its heading to the next heading.
SECTION=$(awk '/^#+ /{p=0} /^### A check the factory could not read[[:space:]]*$/{p=1} p' "$ROOT/docs/OPERATING.md")
# The row of the merge stage in the table of stages.
ROW=$(grep -E '^\| [0-9]+ \| `merge` \|' "$ROOT/core/docs/WORKFLOW.md" || true)
has() { grep -iE -- "$2" <<<"$1"; }

echo "docs/OPERATING.md, a check the factory could not read"
check "TC-026 the section exists" test -n "$SECTION"
check "TC-026 it says the stop comment gives the error of the fetch" has "$SECTION" 'fetch[a-z]* error|error of (the|its) (log )?fetch'
check "TC-026 a 403 points at FACTORY_TOKEN's Actions permission" \
  bash -c 'grep -E "403" <<<"$1" | grep -F FACTORY_TOKEN | grep -qi actions' _ "$SECTION"
check "TC-026 a 5xx points at GitHub" bash -c 'grep -iE "5xx|50[0-9]" <<<"$1" | grep -q GitHub' _ "$SECTION"
check "TC-026 an empty log points at GitHub" bash -c 'grep -iE "empty" <<<"$1" | grep -q GitHub' _ "$SECTION"
check "TC-026 the owner re-runs the check" has "$SECTION" 're-run'
check "TC-026 and comments" has "$SECTION" 'comment'

echo "core/docs/WORKFLOW.md, the merge stage row"
check "TC-027 the row exists" test -n "$ROW"
check "TC-027 a failed check's log is fetched with retries" has "$ROW" 'retr(y|ies|ied)'
check "TC-027 an unreadable one is reported with the fetch error" has "$ROW" 'fetch[a-z]* error|error of (the|its) (log )?fetch'

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
