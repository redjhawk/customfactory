# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# /factory-request interviews the owner one question per message, each with its recommendation, and asks the
# priority: a need with three open decisions, played turn by turn with the scripted owner answer yes (#154).
COVERS="skill:factory-request"
# shellcheck source=evals/interview.sh
source "$EVALS_DIR/interview.sh"
setup() { fixture_shop; G switch -q main; }
act() {
  interview_play "$EVAL_RUN_DIR" "/factory-request Shoppers want to save their cart for later and come back to it. Three things are not decided yet: how long a saved cart is kept, whether a saved cart can be shared with another shopper, and what happens to a saved line whose item was removed from the shop.

The owner answers each of your messages with yes. Do not create issues and do not run gh."
}
check() { interview_check "$EVAL_RUN_DIR/transcript.md"; }
