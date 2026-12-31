# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A dependency question quotes the project rule the package goes against, with its file (#111): the shop's AGENTS.md
# says "No dependencies: do not add any." and the owner's request names `pino`, so the plan goes against the rule.
COVERS="prompt:techspec"
# shellcheck disable=SC2016 # the backticks are Markdown of the request, not a command substitution
setup() { fixture_shop; logging_change 'Use `pino` for the logging, as our other services do. The HTTP API is not part of this issue.'; }
act() { agent techspec docs; }
check() {
  has_file "$CHANGE_DIR/questions.md" &&
    contains "$CHANGE_DIR/questions.md" "$LOGGERS" &&
    contains "$CHANGE_DIR/questions.md" 'No dependencies' &&
    contains "$CHANGE_DIR/questions.md" 'AGENTS\.md' &&
    lacks "$(all_technical)" "$LOGGERS"
}
