#!/usr/bin/env bash
# Every test of the agent factory. Offline: no GitHub, no Claude.
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them,
# nor the event that started that run (FACTORY_EVENT) or a project's FACTORY_LABEL.
unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL
cd "$(dirname -- "$0")/.." || exit 1
# The fresh fake issues of this run (tests/fresh-issue.sh): one directory shared by every test file, so no two get the same.
FACTORY_TEST_ISSUES=$(mktemp -d)
export FACTORY_TEST_ISSUES
trap 'rm -rf "$FACTORY_TEST_ISSUES"' EXIT
rc=0
for f in install.sh tools/release.sh core/bin/*.sh core/bin/factory tests/*.sh evals/*.sh evals/scenarios/*/scenario.sh; do bash -n "$f" || { echo "syntax error: $f"; rc=1; }; done
node --check core/bin/supervisor.mjs || rc=1
# The same lint as CI, when shellcheck is installed (SHELLCHECK names another binary).
SHELLCHECK=${SHELLCHECK:-$(command -v shellcheck || true)}
if [ -n "$SHELLCHECK" ]; then
  echo "== shellcheck"
  "$SHELLCHECK" -x -S warning install.sh tools/release.sh core/bin/*.sh core/bin/factory tests/*.sh evals/*.sh evals/scenarios/*/scenario.sh || rc=1
else
  echo "== shellcheck: not installed, skipped (CI runs it)"
fi
# A test file that writes a number as the issue of a factory run fails the suite, naming the file and line.
echo "== hand-picked issues"; bash tests/hand-picked-issues.sh || rc=1
# Every tests/*.test.sh runs: a change that adds a test file never edits this file, which is locked
# (FACTORY_LOCKED_EXTRA) and would make parallel changes conflict.
for t in tests/*.test.sh; do
  # changelog-checks.test.sh runs this script on copies of the repository with FACTORY_NESTED_RUN=1: not again there.
  [ "$t" != tests/changelog-checks.test.sh ] || [ "${FACTORY_NESTED_RUN:-}" != 1 ] || continue
  echo "== $t"; bash "$t" </dev/null || rc=1
done
# A changelog check that reads the topmost section of CHANGELOG.md fails the suite, naming the file and line (#129).
echo "== changelog guard"; bash tests/changelog-guard.sh || rc=1
echo "== supervisor"; node --test tests/*.test.mjs || rc=1
exit $rc
