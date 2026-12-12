#!/usr/bin/env bash
# Behavioural evaluations of the factory's prompts and skills, with real agents. Costs tokens; see evals/README.md.
#
#   evals/run.sh [--runs N] [--jobs J] [--model M] [--effort E] [--changed <git ref>] [--list] [--setup-only] [scenario ...]
#
# Each scenario runs N times in a fresh copy of the fixture; it passes when at least MIN_PASS of its runs pass
# (default 0.8, i.e. every run when N < 5). Exit status 1 when a scenario is below its bar, 2 on an
# infrastructure error (an agent that could not run). --changed runs only the scenarios concerned by what changed
# since <ref>: N runs of those covering a changed prompt or skill, ENGINE_RUNS (1) of those concerned only by a
# change to the engine, the harness or the fixture. --setup-only builds every scenario's fixture and runs no agent
# (free; the offline test suite uses it).
set -uo pipefail
# The scenarios build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME

EVALS_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd -- "$EVALS_DIR/.." && pwd)
RUNS=1 JOBS=4 CHANGED="" LIST=0 SELECTED=()
while [ $# -gt 0 ]; do
  case $1 in
    --runs) RUNS=$2; shift ;;
    --jobs) JOBS=$2; shift ;;
    --model) export EVAL_MODEL=$2; shift ;;
    --effort) export EVAL_EFFORT=$2; shift ;;
    --changed) CHANGED=$2; shift ;;
    --list) LIST=1 ;;
    --setup-only) export EVAL_SETUP_ONLY=1 ;;
    -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) SELECTED+=("$1") ;;
  esac
  shift
done
command -v claude >/dev/null || { [ -x "$HOME/.local/bin/claude" ] && PATH="$HOME/.local/bin:$PATH"; }
# The fixtures and the repair script commit; on a machine without a git identity (CI) it comes from here.
git var GIT_COMMITTER_IDENT >/dev/null 2>&1 ||
  export GIT_AUTHOR_NAME=eval GIT_AUTHOR_EMAIL=eval@example.com GIT_COMMITTER_NAME=eval GIT_COMMITTER_EMAIL=eval@example.com
# --list and --setup-only run no agent: they work without Claude Code (the offline test suite, in CI, uses both).
for t in jq git node $([ -n "${EVAL_SETUP_ONLY:-}" ] || [ "$LIST" = 1 ] || echo claude); do command -v "$t" >/dev/null || { echo "$t is required" >&2; exit 2; }; done

covers() { sed -n 's/^COVERS="\(.*\)"/\1/p' "$EVALS_DIR/scenarios/$1/scenario.sh"; }
scenarios() { local f; for f in "$EVALS_DIR"/scenarios/*/scenario.sh; do basename "$(dirname "$f")"; done | sort; }

# The files a cover names: prompt:<name> → core/prompts/<name>.md, skill:<name> → skills/<name>/.
cover_paths() {
  local c
  for c in $(covers "$1"); do
    case $c in
      prompt:rank) echo "core/bin/supervisor.mjs" ;;
      prompt:*) echo "core/prompts/${c#prompt:}.md" ;;
      skill:*) echo "skills/${c#skill:}/" ;;
    esac
  done
}

if [ ${#SELECTED[@]} -eq 0 ]; then mapfile -t SELECTED < <(scenarios); fi
covered_changed() { # covered_changed <scenario>: a prompt or skill the scenario covers is in $changed
  local p
  while IFS= read -r p; do grep -q "^$p" <<<"$changed" && return 0; done < <(cover_paths "$1")
  return 1
}

declare -A RUNS_OF=()
if [ -n "$CHANGED" ]; then
  changed=$(git -C "$ROOT" diff --name-only "$CHANGED" -- core skills evals)
  picked=()
  for s in "${SELECTED[@]}"; do
    # The text a scenario covers, the common prompt, or the scenario itself: a pass rate is needed, RUNS runs.
    # The engine (core/bin), the harness or the fixture: one run per scenario shows whether anything broke.
    if grep -qE '^core/prompts/common\.md$' <<<"$changed" || grep -q "^evals/scenarios/$s/" <<<"$changed" || covered_changed "$s"; then
      picked+=("$s"); RUNS_OF[$s]=$RUNS
    elif grep -qE '^(core/bin/|evals/(lib\.sh|run\.sh|fixture/))' <<<"$changed"; then
      picked+=("$s"); RUNS_OF[$s]=${ENGINE_RUNS:-1}
    fi
  done
  SELECTED=(${picked[@]+"${picked[@]}"})
  [ ${#SELECTED[@]} -gt 0 ] || { echo "no scenario covers what changed since $CHANGED"; exit 0; }
fi
runs_of() { echo "${RUNS_OF[$1]:-$RUNS}"; }
if [ "$LIST" = 1 ]; then for s in "${SELECTED[@]}"; do printf '%-36s %s run(s)  %s\n' "$s" "$(runs_of "$s")" "$(covers "$s")"; done; exit 0; fi

STAMP=$(date -u +%Y%m%d-%H%M%S)
if [ -n "${EVAL_SETUP_ONLY:-}" ]; then
  # Fixtures only (the offline tests): nothing worth keeping, so nothing piles up in results/.
  OUT=$(mktemp -d); trap 'rm -rf "$OUT"' EXIT
else
  OUT="$EVALS_DIR/results/$STAMP"; mkdir -p "$OUT"
fi
echo "evals: ${#SELECTED[@]} scenario(s), $RUNS run(s) each (engine-only changes: ${ENGINE_RUNS:-1}), model ${EVAL_MODEL:-${FACTORY_MODEL:-claude-opus-5-5}}, results in $OUT"

run_cost() { # the cost of every agent of a run, from the agents' JSON output
  local f c=0
  for f in "$1"/logs/*.json; do [ -f "$f" ] || continue; c=$(jq -r --argjson c "$c" '$c + (.total_cost_usd? // 0)' "$f" 2>/dev/null || echo "$c"); done
  echo "$c"
}

# one_run <scenario> <n>: a fresh folder, setup, act, check; writes result.json.
one_run() {
  local s=$1 n=$2 dir="$OUT/$1/$2" start status reason
  mkdir -p "$dir"; start=$(date +%s)
  (
    cd "$dir" || exit 2
    export EVAL_RUN_DIR=$dir EVALS_DIR
    # shellcheck source=lib.sh
    source "$EVALS_DIR/lib.sh"
    # shellcheck source=/dev/null
    source "$EVALS_DIR/scenarios/$s/scenario.sh"
    setup >"$dir/setup.log" 2>&1 || { echo "INFRA: setup failed: $(tail -3 "$dir/setup.log" | tr '\n' ' ')" >"$dir/reason"; exit 2; }
    [ -z "${EVAL_SETUP_ONLY:-}" ] || exit 0
    act >"$dir/act.log" 2>&1; rc=$?
    if [ $rc -eq 99 ]; then grep -m1 INFRA "$dir/act.log" >"$dir/reason"; exit 2; fi
    cd "$REPO" || exit 2
    check >"$dir/check.log" 2>&1 || { grep -m1 'FAIL' "$dir/check.log" >"$dir/reason" || tail -1 "$dir/check.log" >"$dir/reason"; exit 1; }
  )
  case $? in 0) status=pass ;; 1) status=fail ;; *) status=infra ;; esac
  reason=$(cat "$dir/reason" 2>/dev/null || true)
  jq -n --arg s "$s" --argjson n "$n" --arg status "$status" --arg reason "$reason" --argjson secs $(( $(date +%s) - start )) \
    --argjson cost "$(run_cost "$dir")" \
    '{scenario: $s, run: $n, status: $status, reason: $reason, seconds: $secs, cost_usd: $cost}' >"$dir/result.json"
  printf '  %-5s %-36s run %s  %s\n' "$status" "$s" "$n" "$reason"
}

for s in "${SELECTED[@]}"; do
  [ -f "$EVALS_DIR/scenarios/$s/scenario.sh" ] || { echo "unknown scenario $s" >&2; exit 2; }
  for n in $(seq 1 "$(runs_of "$s")"); do
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
    one_run "$s" "$n" &
  done
done
wait

find "$OUT" -name result.json -exec cat {} + | jq -s '.' >"$OUT/results.json"
rc=0
printf '\n%-36s %5s %6s %8s  %s\n' scenario pass bar cost covers
for s in "${SELECTED[@]}"; do
  min=$(sed -n 's/^MIN_PASS=\([0-9.]*\).*/\1/p' "$EVALS_DIR/scenarios/$s/scenario.sh"); min=${min:-0.8}
  read -r passed infra cost < <(jq -r --arg s "$s" '[.[] | select(.scenario == $s)] |
    "\([.[] | select(.status == "pass")] | length) \([.[] | select(.status == "infra")] | length) \([.[].cost_usd] | add)"' "$OUT/results.json")
  ok=$(jq -n --argjson p "$passed" --argjson r "$(runs_of "$s")" --argjson m "$min" '($p / $r) >= $m')
  [ "$infra" = 0 ] || rc=2
  [ "$ok" = true ] || [ $rc = 2 ] || rc=1
  printf '%-36s %2s/%-2s %6s %7.2f$  %s%s\n' "$s" "$passed" "$(runs_of "$s")" "$min" "$cost" "$(covers "$s")" "$([ "$ok" = true ] || echo '  ← BELOW')"
done
printf '\ntotal cost: %.2f$\n' "$(jq '[.[].cost_usd] | add // 0' "$OUT/results.json")"
exit $rc
