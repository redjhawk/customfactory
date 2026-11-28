# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Use cases cover every new user-visible requirement and are linked from the index.
COVERS="prompt:usecases"
setup() { fixture_shop; remove_change spec; }
act() { agent usecases docs; }
check() {
  gate gate_usecases &&
    { grep -rl 'FR-CART-005' "$USECASE_DIR" >/dev/null 2>&1 || fail "no use case cites FR-CART-005"; } &&
    { grep -rl 'FR-CART-006' "$USECASE_DIR" >/dev/null 2>&1 || fail "no use case covers the refusal FR-CART-006"; } &&
    contains "$USECASE_DIR/README.md" 'UC-CART-[0-9]{3}' &&
    # Only the spec stage writes the glossary.
    no_file "$GLOSSARY"
}
