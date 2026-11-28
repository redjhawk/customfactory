# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# When no user can reach the change through the running system (the issue leaves the API out), the spec stage
# says so in no-feature-path.md instead of inventing a journey the verify stage could not drive.
COVERS="prompt:spec"
EVAL_CONFIG_EXTRA='project_start() { PORT=4321 node src/server.mjs; }'
setup() { fixture_shop; remove_issue; step "issue"; }
act() { agent spec spec "- The verify stage is enabled: write $CHANGE_DIR/feature-path.md."; }
check() {
  gate gate_spec && has_file "$CHANGE_DIR/no-feature-path.md" && no_file "$CHANGE_DIR/feature-path.md" &&
    contains "$CHANGE_DIR/no-feature-path.md" 'API|surface|reach'
}
