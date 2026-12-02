# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The whole factory on a small change: the owner labelled the issue factory:small, so the run has no use cases and
# no technical specification. The result must still pass the reference tests and catch every wrong implementation.
COVERS="prompt:common"
MIN_PASS=0.6
# shellcheck source=../pipeline-remove-item/scenario.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../pipeline-remove-item/scenario.sh"
eval "pipeline_setup() $(declare -f setup | tail -n +2)"
eval "pipeline_act() $(declare -f act | tail -n +2)"
eval "pipeline_check() $(declare -f check | tail -n +2)"
setup() { pipeline_setup; echo factory:small >"$EVAL_RUN_DIR/gh/labels"; }
act() { pipeline_act; }
check() {
  ! grep -qE 'agent (usecases|techspec) ' "$EVAL_RUN_DIR/run.log" || { fail "a small change ran $(grep -oE 'agent (usecases|techspec) ' "$EVAL_RUN_DIR/run.log" | head -1)"; return 1; }
  pipeline_check
}
