#!/usr/bin/env bash
# The log of a failed check that holds terminal escape sequences (colours): a recent gh refuses to print it without
# --allow-escape-sequences, an older gh does not know that option. fetch_check_log of core/bin/factory.sh on a fake gh
# of each kind. Offline.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
check() { local n=$1; shift; if "$@"; then PASS=$((PASS + 1)); echo "  ok   $n"; else FAILS=$((FAILS + 1)); echo "  FAIL $n"; fi; }

# The function under test, with what it calls.
eval "$(awk '/^fetch_check_log\(\) \{/ {on = 1} on; on && /^}/ {exit}' "$ROOT/core/bin/factory.sh")"
gate_log() { cat; }
log() { echo "$*" >>"$WORK/run.log"; }
export REPO=owner/repo RETRY_ATTEMPT=1

LINE='2026-12-28T05:50:00.0000000Z '$'\e[1m\e[31m''FAIL'$'\e[0m'' techspec below its bar'
REFUSAL='the response contains terminal escape sequences; pass --allow-escape-sequences to output it anyway'
# gh <args>: GH_KIND says which gh answers; every call is noted.
gh() {
  echo "$*" >>"$WORK/calls"
  case $GH_KIND:$* in
    recent:*--allow-escape-sequences*) printf '%s\n' "$LINE" ;;
    recent:*) echo "$REFUSAL" >&2; return 1 ;;
    old:*--allow-escape-sequences*) echo 'unknown flag: --allow-escape-sequences' >&2; return 1 ;;
    old:*) printf '%s\n' "$LINE" ;;
    broken:*) echo 'HTTP 403: Resource not accessible' >&2; return 1 ;;
  esac
}
fetch() { GH_KIND=$1; : >"$WORK/calls"; : >"$WORK/run.log"; rm -f "$WORK"/c.*; fetch_check_log evals 7 "$WORK/c.log"; }
calls() { wc -l <"$WORK/calls"; }
CLEAN='FAIL techspec below its bar'

echo "a recent gh, which refuses escape sequences"
fetch recent; rc=$?
check "the log is read in the same attempt" test "$rc" = 0
check "it holds the line without timestamp and colours" test "$(cat "$WORK/c.log")" = "$CLEAN"
check "no failed attempt is logged and no error is left" test ! -s "$WORK/run.log" -a ! -e "$WORK/c.err"
echo "an older gh, which does not know the option"
fetch old; rc=$?
check "the log is read, without colours" test "$rc:$(cat "$WORK/c.log")" = "0:$CLEAN"
check "the option is never passed to it" test "$(calls):$(grep -c -- --allow "$WORK/calls")" = 1:0
echo "another error"
fetch broken; rc=$?
check "the attempt fails with that error, without a second request" test "$rc:$(calls):$(cat "$WORK/c.err")" = "1:1:HTTP 403: Resource not accessible"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
