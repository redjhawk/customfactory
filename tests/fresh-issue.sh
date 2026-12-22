# shellcheck shell=bash
# Fresh fake issues for the factory's own tests (#128): a test file sources this file, then takes each issue it runs the
# factory on once, with ISSUE=$(fresh_issue), and uses "$ISSUE" everywhere. No two requests of one suite run get the same
# number: tests/run.sh exports FACTORY_TEST_ISSUES, a directory where each number handed out is claimed by an exclusive
# file creation (atomic, so subshells, background processes and other test files never get it again). A file run alone
# gets a directory of its own.
if [ -z "${FACTORY_TEST_ISSUES:-}" ]; then
  FACTORY_TEST_ISSUES=$(mktemp -d)
  export FACTORY_TEST_ISSUES
  # Removed on exit unless the sourcing script has its own EXIT trap (then the small directory stays in $TMPDIR).
  # shellcheck disable=SC2064
  [ -n "$(trap -p EXIT)" ] || trap "rm -rf '$FACTORY_TEST_ISSUES'" EXIT
fi

# fresh_issue: prints a positive whole number that no other request of this suite run got
fresh_issue() {
  local dir=$FACTORY_TEST_ISSUES claims n
  [ -d "$dir" ] && [ -w "$dir" ] || { echo "fresh_issue: cannot claim an issue in '$dir'" >&2; return 1; }
  # Start above the claims already made, so a request does not try every number taken before it.
  claims=("$dir"/*)
  n=${#claims[@]}
  [ -e "${claims[0]}" ] || n=0
  n=$((1000 + n))
  until (set -C; : >"$dir/$n") 2>/dev/null; do
    [ -w "$dir" ] || { echo "fresh_issue: cannot claim an issue in '$dir'" >&2; return 1; }
    n=$((n + 1))
  done
  echo "$n"
}
