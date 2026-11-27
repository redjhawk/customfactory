#!/usr/bin/env bash
# Every test of the agent factory. Offline: no GitHub, no Claude.
set -uo pipefail
cd "$(dirname -- "$0")/.."
rc=0
for f in install.sh core/bin/*.sh core/bin/factory tests/*.sh evals/*.sh evals/scenarios/*/scenario.sh; do bash -n "$f" || { echo "syntax error: $f"; rc=1; }; done
node --check core/bin/supervisor.mjs || rc=1
for t in tests/static.test.sh tests/install.test.sh tests/gates.test.sh tests/e2e.test.sh; do
  echo "== $t"; bash "$t" </dev/null || rc=1
done
echo "== supervisor"; node --test tests/ || rc=1
exit $rc
