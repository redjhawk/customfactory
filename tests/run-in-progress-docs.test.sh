#!/usr/bin/env bash
# The documentation of #232 (docs/specifications/run-in-progress): core/docs/WORKFLOW.md, section Supervisor and repair,
# says that a run cancelled before its job ran any step counts as never run and that an issue with a run in progress is
# in development whatever newer runs were cancelled; the changelog has the entry. Offline.
set -uo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() {
  local name=$1 problems=$2 line
  if [ -z "$problems" ]; then ok "$name"; return; fi
  ko "$name"
  while IFS= read -r line; do printf '       %s\n' "$line"; done <<<"$problems"
}

section() { awk -v h="$2" '$0 == h {on = 1; next} on && /^## / {exit} on' "$1"; }
sentences() { sed 's/\([.;]\) /\1\n/g'; }
# Read whole, never piped into grep -q: its early exit would kill the writer and pipefail fail the check (#230).
SUP=$(section core/docs/WORKFLOW.md '## Supervisor and repair')
SENT=$(sentences <<<"$SUP")

p=""
[ -n "$SUP" ] || p+="core/docs/WORKFLOW.md has no section Supervisor and repair"$'\n'
never=$(grep -i 'cancel' <<<"$SENT" | grep -i 'step' | grep -iE 'never (run|ran)')
[ -n "$never" ] ||
  p+="Supervisor and repair has no sentence saying that a run cancelled before its job ran any step counts as never run"$'\n'
expect "TC-015 core/docs/WORKFLOW.md, Supervisor and repair, says a run cancelled before its job ran a step counts as never run" "$p"

p=""
[ -n "$SUP" ] || p+="core/docs/WORKFLOW.md has no section Supervisor and repair"$'\n'
busy=$(grep -i 'in progress' <<<"$SENT" | grep -i 'in development' | grep -i 'cancel')
[ -n "$busy" ] ||
  p+="Supervisor and repair has no sentence saying that an issue with a run in progress is in development whatever newer runs were cancelled"$'\n'
expect "TC-015 core/docs/WORKFLOW.md, Supervisor and repair, says an issue with a run in progress is in development whatever newer runs were cancelled" "$p"

ENTRY='The supervisor no longer takes an issue whose run is working for one cancelled by hand when a newer run of it was cancelled while waiting, so it never launches more issues than FACTORY_MAX_ACTIVE.'
p=""
# The fragment until the daily release, CHANGELOG.md after it: both are read together.
changelog=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qF -- "$ENTRY" <<<"$changelog" ||
  p+="neither CHANGELOG.md nor a changelog.d/ fragment has the sentence: $ENTRY"$'\n'
for f in changelog.d/*.md; do
  if [ "$f" != changelog.d/README.md ] && grep -qF -- "$ENTRY" "$f"; then
    bash tools/release.sh check "$f" >/dev/null 2>&1 || p+="$f does not pass tools/release.sh check"$'\n'
  fi
done
expect "TC-016 the changelog has the sentence: the supervisor no longer takes an issue whose run is working for one cancelled by hand" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
