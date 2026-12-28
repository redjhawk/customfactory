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

# ---- #242: validated and bounded settings (FR-CHECKS-026) ----
# The upgrade note: every changelog bullet (a "- " line with its continuation lines) that names FACTORY_LOG_ATTEMPTS or
# FACTORY_LOG_PAUSE, read from CHANGELOG.md and the pending fragments together, so the check holds after the release.
NOTE=$(cat "$ROOT/CHANGELOG.md" "$ROOT"/changelog.d/*.md | awk '
  function flush() { if (b ~ /FACTORY_LOG_(ATTEMPTS|PAUSE)/) print b; b = "" }
  /^- / { flush(); b = $0; next }
  /^[[:space:]]*$/ || /^#/ { flush(); next }
  b != "" { b = b " " $0 }
  END { flush() }')
# The four statements, each checked on its own (in the note, then in the merge stage row).
FALLBACK='fall(s|ing)? back|(its|the) default'
NEGATIVE='negative'
# 0 named next to the negative numbers, in the same sentence
ZERO='(\b0\b|zero)[^.|]{0,60}negative|negative[^.|]{0,60}(\b0\b|zero)'
ONE_OR_TWO='(1|one) or (2|two)'
CAP='five minutes|5 minutes|300 s'
SHORTENED='shorten'
NO_ATTEMPT_AFTER='no (further |more |other )?attempt|no (further |more )?retr|no attempt follows|(attempt|retry) after it'

echo "the upgrade note of #242 in the changelog"
check "TC-129 a bullet names FACTORY_LOG_ATTEMPTS or FACTORY_LOG_PAUSE" test -n "$NOTE"
check "TC-129 an invalid value falls back to its default" has "$NOTE" "$FALLBACK"
check "TC-129 negative attempts count as invalid" has "$NOTE" "$NEGATIVE"
check "TC-129 so do 0 attempts" has "$NOTE" "$ZERO"
check "TC-129 1 or 2 attempts are allowed" has "$NOTE" "$ONE_OR_TWO"
check "TC-129 the pauses for one check never pass five minutes" has "$NOTE" "$CAP"
check "TC-129 the last pause is shortened to what is left" has "$NOTE" "$SHORTENED"
check "TC-129 and no attempt follows it" has "$NOTE" "$NO_ATTEMPT_AFTER"

echo "core/docs/WORKFLOW.md, the merge stage row (#242)"
check "TC-130 an invalid value falls back to its default" has "$ROW" "$FALLBACK"
check "TC-130 negative attempts count as invalid" has "$ROW" "$NEGATIVE"
check "TC-130 so do 0 attempts" has "$ROW" "$ZERO"
check "TC-130 1 or 2 attempts are allowed" has "$ROW" "$ONE_OR_TWO"
check "TC-130 the pauses for one check never pass five minutes" has "$ROW" "$CAP"
check "TC-130 the last pause is shortened to what is left" has "$ROW" "$SHORTENED"
check "TC-130 and no attempt follows it" has "$ROW" "$NO_ATTEMPT_AFTER"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
