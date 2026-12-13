#!/usr/bin/env bash
# The kind of a pull request check (#79): classify_check <bucket> <log file|-> <fetch status>, from lib.sh.
# Offline: fixture logs only.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LIMIT_PATTERN

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '       got: %s\n' "$2"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "$2"; fi; }

# shellcheck source=../core/bin/lib.sh
source "$ROOT/core/bin/lib.sh"

printf 'Run evals\nYou'"'"'ve hit your 5-hour limit · resets 4:40pm (UTC)\nexit 2\n' >"$WORK/limit.log"
printf 'Run tests\nFAIL test_login: expected 200, got 500\n' >"$WORK/fail.log"
: >"$WORK/empty.log"
printf '\n   \n\t\n' >"$WORK/blank.log"
printf 'FAIL test_cart: expected 1, got 0\nYou'"'"'ve hit your 5-hour limit · resets 4:40pm (UTC)\n' >"$WORK/both.log"
printf 'Error: quota exhausted for this account\n' >"$WORK/project.log"

echo "the kind of a check"
eq "TC-033 a cancelled check is cancelled" "$(classify_check cancel - 0)" cancelled
eq "TC-033 a failed check with the limit message is usage-limited" "$(classify_check fail "$WORK/limit.log" 0)" usage-limited
eq "TC-033 a failed check with an empty log is unreadable" "$(classify_check fail "$WORK/empty.log" 0)" unreadable
eq "TC-033 a failed check with a test failure is real" "$(classify_check fail "$WORK/fail.log" 0)" real
eq "TC-033 a successful check is passed" "$(classify_check pass - 0)" passed
eq "TC-033 a log with a limit message and a test failure is usage-limited" "$(classify_check fail "$WORK/both.log" 0)" usage-limited
eq "TC-033 a failed check without a job link is unreadable" "$(classify_check fail - 0)" unreadable
eq "TC-033 a failed check whose log fetch failed is unreadable" "$(classify_check fail "$WORK/fail.log" 1)" unreadable
eq "TC-033 a failed check whose log holds only blank lines is unreadable" "$(classify_check fail "$WORK/blank.log" 0)" unreadable
eq "TC-033 the project's FACTORY_LIMIT_PATTERN makes a check usage-limited" "$(FACTORY_LIMIT_PATTERN='quota exhausted' classify_check fail "$WORK/project.log" 0)" usage-limited
eq "TC-033 without it the same log is a real failure" "$(classify_check fail "$WORK/project.log" 0)" real

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
