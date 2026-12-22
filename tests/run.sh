#!/usr/bin/env bash
# Every test of the agent factory. Offline: no GitHub, no Claude.
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them,
# nor the event that started that run (FACTORY_EVENT) or a project's FACTORY_LABEL.
unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL
cd "$(dirname -- "$0")/.." || exit 1
rc=0
for f in install.sh core/bin/*.sh core/bin/factory tests/*.sh evals/*.sh evals/scenarios/*/scenario.sh; do bash -n "$f" || { echo "syntax error: $f"; rc=1; }; done
node --check core/bin/supervisor.mjs || rc=1
# The same lint as CI, when shellcheck is installed (SHELLCHECK names another binary).
SHELLCHECK=${SHELLCHECK:-$(command -v shellcheck || true)}
if [ -n "$SHELLCHECK" ]; then
  echo "== shellcheck"
  "$SHELLCHECK" -x -S warning install.sh core/bin/*.sh core/bin/factory tests/*.sh evals/*.sh evals/scenarios/*/scenario.sh || rc=1
else
  echo "== shellcheck: not installed, skipped (CI runs it)"
fi
for t in tests/static.test.sh tests/interview.test.sh tests/install.test.sh tests/gates.test.sh tests/classify-check.test.sh tests/checks.test.sh tests/e2e.test.sh tests/tickets.test.sh tests/components.test.sh tests/placeholders.test.sh tests/setup.test.sh tests/log-groups.test.sh tests/progress-comment.test.sh tests/run-summary.test.sh tests/folder-rules.test.sh tests/supervisor-priority.test.sh tests/testing-rules.test.sh tests/ai-requests.test.sh tests/launch-without-label.test.sh tests/priority-migration.test.sh tests/priority-migration-docs.test.sh tests/priority-migration-traceability.test.sh tests/priority-migration-label-definitions.test.sh tests/changelog-checks.test.sh; do
  # changelog-checks.test.sh runs this script on copies of the repository with FACTORY_NESTED_RUN=1: not again there.
  [ "$t" != tests/changelog-checks.test.sh ] || [ "${FACTORY_NESTED_RUN:-}" != 1 ] || continue
  echo "== $t"; bash "$t" </dev/null || rc=1
done
echo "== supervisor"; node --test tests/*.test.mjs || rc=1
exit $rc
