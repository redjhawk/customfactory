#!/usr/bin/env bash
# The retry helper of the log fetch of a failed check (#180): retry_attempts <fn> [args...], from lib.sh, with its
# default settings. A `sleep` stub first on PATH records each pause without waiting. Offline.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LOG_ATTEMPTS FACTORY_LOG_PAUSE

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '       got: %s\n' "$2"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "$2"; fi; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }

mkdir -p "$WORK/bin"
SLEEPLOG=$WORK/sleep.log; CALLS=$WORK/calls; export SLEEPLOG
printf '#!/bin/sh\necho "$1" >>"$SLEEPLOG"\nexit 0\n' >"$WORK/bin/sleep"; chmod +x "$WORK/bin/sleep"
export PATH="$WORK/bin:$PATH"

# shellcheck source=../core/bin/lib.sh
source "$ROOT/core/bin/lib.sh"

# flaky <failures>: fails its first <failures> calls, then succeeds; each call adds a line to $CALLS.
flaky() { echo call >>"$CALLS"; [ "$(wc -l <"$CALLS")" -gt "$1" ]; }
never() { echo call >>"$CALLS"; return 1; }
calls() { if [ -f "$CALLS" ]; then wc -l <"$CALLS" | tr -d ' '; else echo 0; fi; }
pauses() { if [ -f "$SLEEPLOG" ]; then wc -l <"$SLEEPLOG" | tr -d ' '; else echo 0; fi; }
reset() { rm -f "$CALLS" "$SLEEPLOG"; }
# run <fn> [args...]: retry_attempts in a subshell (it may exit on its own); its status in RC
RC=0
run() { RC=0; (retry_attempts "$@") >/dev/null 2>&1 || RC=$?; }
# increasing: each recorded pause is greater than the one before
increasing() { awk 'NR > 1 && $1 + 0 <= prev + 0 {bad = 1} {prev = $1} END {exit bad || NR < 2}' "$SLEEPLOG"; }
# total_within <max>: the pauses add up to more than 0 and at most <max> seconds
total_within() { awk -v max="$1" '{s += $1} END {exit !(s > 0 && s <= max)}' "$SLEEPLOG"; }

echo "a fetch that fails N times, then succeeds"
for n in 0 1 2; do
  reset; run flaky "$n"
  eq "TC-006 after $n failures it succeeds" "$RC" 0
  eq "TC-006 after $n failures it made $((n + 1)) calls" "$(calls)" "$((n + 1))"
  eq "TC-006 after $n failures it paused $n times" "$(pauses)" "$n"
done

echo "a fetch that always fails"
reset; run never
check "TC-008 it returns a failure" test "$RC" -ne 0
check "TC-008 after at least 3 calls" test "$(calls)" -ge 3
check "TC-008 with a pause between each call and the next" test "$(pauses)" = "$(( $(calls) - 1 ))"
check "TC-008 each pause longer than the one before" increasing
check "TC-009 the pauses add up to more than 0 and at most five minutes" total_within 300

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
