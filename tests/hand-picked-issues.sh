#!/usr/bin/env bash
# tests/hand-picked-issues.sh [folder]: refuses a test file that writes a number as the issue of a factory run (#128).
# Scans folder/*.test.sh and folder/*.test.mjs (default: the tests/ folder of this script) and reports each line where a
# number follows `factory run` (or a variable naming the factory, then `run`) or a helper that runs the factory. A test
# asks for a fresh issue instead: ISSUE=$(fresh_issue) from tests/fresh-issue.sh. Whoever adds a helper that runs the
# factory on an issue adds its name to HELPERS. Exit 0 with one pass line, 1 when a line is reported or a file is unreadable.
set -uo pipefail
dir=${1:-$(dirname -- "$0")}
HELPERS='run_factory|start|full_run|factory_run|run_issue'
PATTERNS=(
  -e "(^|[^[:alnum:]_./-])($HELPERS)[[:space:]]+[\"']?[0-9]"
  -e "(^|[^[:alnum:]_])(factory|FACTORY)[\"'}]?[[:space:]]+run[[:space:]]+[\"']?[0-9]"
)
[ -d "$dir" ] || { echo "hand-picked-issues: no folder '$dir'" >&2; exit 1; }
rc=0 found=0
for f in "$dir"/*; do
  case $f in *.test.sh | *.test.mjs) ;; *) continue ;; esac
  [ -f "$f" ] && [ -r "$f" ] || { echo "hand-picked-issues: cannot read $f" >&2; rc=1; continue; }
  while IFS= read -r m; do
    printf '%s:%s: %s\n' "$f" "${m%%:*}" "${m#*:}"
    found=1
  done < <(grep -nE "${PATTERNS[@]}" -- "$f")
done
if [ "$found" = 1 ]; then
  echo "a test picks its fake issue by hand: ask for a fresh issue: ISSUE=\$(fresh_issue) (tests/fresh-issue.sh), and use \"\$ISSUE\""
  exit 1
fi
[ "$rc" = 0 ] || exit 1
echo "ok   no test picks its fake issue by hand"
