#!/usr/bin/env bash
# Every test of the agent factory. Offline: no GitHub, no Claude.
set -uo pipefail
cd "$(dirname -- "$0")/.." || exit 1
# A factory run exports FACTORY_HOME; the tests' throw-away repositories must load their own config (docs/adr/0005).
unset -v FACTORY_HOME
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
for t in tests/static.test.sh tests/install.test.sh tests/gates.test.sh tests/e2e.test.sh tests/tickets.test.sh tests/components.test.sh; do
  echo "== $t"; bash "$t" </dev/null || rc=1
done
echo "== supervisor"; node --test tests/*.test.mjs || rc=1
# Last: it runs this suite again under other FACTORY_HOME values (those nested runs skip it).
echo "== tests/environment.test.sh"; bash tests/environment.test.sh </dev/null || rc=1
exit $rc
