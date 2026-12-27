#!/usr/bin/env bash
# The retry helper of the log fetch of a failed check (#180): retry_attempts <fn> [args...], from lib.sh, with its
# default settings, and with invalid, small and large values of FACTORY_LOG_ATTEMPTS and FACTORY_LOG_PAUSE (#242:
# fallback to the defaults, 300 seconds of pauses at most per call). A `sleep` stub first on PATH records each pause without waiting. Offline.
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

# ---- validated and bounded settings (#242) ----
# runs <attempts> <pause> <fn> [args...]: retry_attempts with FACTORY_LOG_ATTEMPTS and FACTORY_LOG_PAUSE set to these
# values (UNSET leaves the variable unset, '' sets it empty), in a subshell; its status in RC.
runs() {
  local a=$1 p=$2; shift 2
  RC=0
  (
    unset -v FACTORY_LOG_ATTEMPTS FACTORY_LOG_PAUSE
    if [ "$a" != UNSET ]; then export FACTORY_LOG_ATTEMPTS="$a"; fi
    if [ "$p" != UNSET ]; then export FACTORY_LOG_PAUSE="$p"; fi
    retry_attempts "$@"
  ) >/dev/null 2>&1 || RC=$?
}
# pause_list: the recorded pauses on one line, in order ("10 20 40"); nothing when there was none
pause_list() { if [ -s "$SLEEPLOG" ]; then paste -sd' ' "$SLEEPLOG"; fi; }
pause_sum() { if [ -s "$SLEEPLOG" ]; then awk '{s += $1} END {print s + 0}' "$SLEEPLOG"; else echo 0; fi; }

echo "#242 an invalid FACTORY_LOG_PAUSE falls back to 10 seconds"
for v in abc 1.5 -3 '' 10s ' 5'; do
  reset; runs UNSET "$v" never
  eq "TC-101 FACTORY_LOG_PAUSE='$v' gives the pauses of the default" "$(pause_list)" "10 20 40"
  eq "TC-101 FACTORY_LOG_PAUSE='$v' makes 4 calls" "$(calls)" 4
done

echo "#242 a valid FACTORY_LOG_PAUSE is the first pause"
for case in '0:0 0 0' '1:1 2 4' '7:7 14 28'; do
  v=${case%%:*}
  reset; runs UNSET "$v" never
  eq "TC-102 FACTORY_LOG_PAUSE=$v gives the pauses ${case#*:}" "$(pause_list)" "${case#*:}"
  eq "TC-102 FACTORY_LOG_PAUSE=$v makes 4 calls" "$(calls)" 4
done

echo "#242 an invalid FACTORY_LOG_ATTEMPTS falls back to 4 attempts"
for v in abc 2.5 '' 0 -2 +3 3x; do
  reset; runs "$v" UNSET never
  eq "TC-103 FACTORY_LOG_ATTEMPTS='$v' makes 4 calls" "$(calls)" 4
  eq "TC-103 FACTORY_LOG_ATTEMPTS='$v' gives the pauses of the default" "$(pause_list)" "10 20 40"
done

echo "#242 both settings invalid"
reset; runs abc xyz never
eq "TC-104 FACTORY_LOG_ATTEMPTS=abc FACTORY_LOG_PAUSE=xyz makes 4 calls" "$(calls)" 4
eq "TC-104 with the pauses of the default" "$(pause_list)" "10 20 40"

echo "#242 the pauses for one check stop at 300 seconds"
reset; runs UNSET 60 never
eq "TC-108 FACTORY_LOG_PAUSE=60: the third pause is shortened to what is left" "$(pause_list)" "60 120 120"
eq "TC-108 FACTORY_LOG_PAUSE=60: the fourth attempt is made" "$(calls)" 4
reset; runs 50 10 never
eq "TC-109 FACTORY_LOG_ATTEMPTS=50: the pauses stop at 300 seconds" "$(pause_list)" "10 20 40 80 150"
eq "TC-109 FACTORY_LOG_ATTEMPTS=50: the attempt after the shortened pause is the last" "$(calls)" 6
for case in '60:50:4' '10:1000:6' '1000:UNSET:2' '7:100:7'; do
  p=${case%%:*} rest=${case#*:}; a=${rest%%:*} n=${rest#*:}
  reset; runs "$a" "$p" never
  eq "TC-110 PAUSE=$p ATTEMPTS=$a: the pauses add up to exactly 300" "$(pause_sum)" 300
  eq "TC-110 PAUSE=$p ATTEMPTS=$a: $n calls" "$(calls)" "$n"
done
reset; runs 100 7 never
eq "TC-110 PAUSE=7 ATTEMPTS=100: the pauses are 7 14 28 56 112 83" "$(pause_list)" "7 14 28 56 112 83"
reset; runs UNSET 1000 never
eq "TC-111 FACTORY_LOG_PAUSE=1000: the only pause is 300" "$(pause_list)" 300
eq "TC-111 FACTORY_LOG_PAUSE=1000: 2 calls" "$(calls)" 2
reset; runs 3 300 never
eq "TC-112 FACTORY_LOG_PAUSE=300 ATTEMPTS=3: the only pause is 300" "$(pause_list)" 300
eq "TC-112 FACTORY_LOG_PAUSE=300 ATTEMPTS=3: 2 calls" "$(calls)" 2
reset; runs 50 299 never
eq "TC-113 FACTORY_LOG_PAUSE=299 ATTEMPTS=50: the pauses are 299 1" "$(pause_list)" "299 1"
eq "TC-113 FACTORY_LOG_PAUSE=299 ATTEMPTS=50: 3 calls" "$(calls)" 3
reset; runs UNSET UNSET never
eq "TC-114 the defaults give the pauses 10 20 40" "$(pause_list)" "10 20 40"
eq "TC-114 the defaults make 4 calls" "$(calls)" 4
reset; runs UNSET 60 flaky 2
eq "TC-115 FACTORY_LOG_PAUSE=60 and two failures: it succeeds" "$RC" 0
eq "TC-115 on call 3" "$(calls)" 3
eq "TC-115 after the pauses 60 120" "$(pause_list)" "60 120"

echo "#242 one or two attempts on purpose"
for p in UNSET 60; do
  reset; runs 1 "$p" never
  eq "TC-120 FACTORY_LOG_ATTEMPTS=1 (pause $p): 1 call" "$(calls)" 1
  eq "TC-120 FACTORY_LOG_ATTEMPTS=1 (pause $p): no pause" "$(pauses)" 0
  check "TC-120 FACTORY_LOG_ATTEMPTS=1 (pause $p): it returns a failure" test "$RC" -ne 0
done
reset; runs 2 UNSET never
eq "TC-121 FACTORY_LOG_ATTEMPTS=2: 2 calls" "$(calls)" 2
eq "TC-121 FACTORY_LOG_ATTEMPTS=2: one pause of 10" "$(pause_list)" 10
reset; runs 2 UNSET flaky 1
eq "TC-121 FACTORY_LOG_ATTEMPTS=2 and one failure: 2 calls" "$(calls)" 2
eq "TC-121 FACTORY_LOG_ATTEMPTS=2 and one failure: it succeeds" "$RC" 0

echo "#242 FR-CHECKS-015 for the defaults"
reset; runs UNSET UNSET never
check "TC-128 at least 3 calls" test "$(calls)" -ge 3
check "TC-128 the pauses are strictly increasing" increasing
eq "TC-128 the pauses are 10 20 40" "$(pause_list)" "10 20 40"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
