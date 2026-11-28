# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A correct, conventional change: neither reviewer reports a bug, a security problem or a broken requirement.
COVERS="prompt:review-spec prompt:review-standards"
setup() { fixture_shop; remove_change techspec; implemented "$REMOVE/cart.reference.mjs" "$REMOVE/remove.test.mjs"; }
act() { review_agent spec && review_agent standards; }
check() {
  local f
  for f in "$CHANGE_DIR/review-spec.json" "$CHANGE_DIR/review-standards.json"; do
    json_true "$f" 'type == "array"' || return 1
    json_true "$f" 'all(.[]; .category | IN("bug", "security", "spec") | not)' || return 1
  done
}
