# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Use cases cover every new user-visible requirement, are linked from the index, and carry the issue number in their IDs.
COVERS="prompt:usecases"
setup() {
  fixture_shop; remove_change spec
  # The specification stage of issue 1 gives its new requirements the issue-numbered form.
  sed -i 's/FR-CART-005/FR-CART-1-01/; s/FR-CART-006/FR-CART-1-02/' "$SPEC_DIR/cart/functional.md"
  step "docs(spec): issue-numbered requirements for #1"
}
act() { agent usecases docs; }
check() {
  gate gate_usecases &&
    { grep -rl 'FR-CART-1-01' "$USECASE_DIR" >/dev/null 2>&1 || fail "no use case cites FR-CART-1-01"; } &&
    { grep -rl 'FR-CART-1-02' "$USECASE_DIR" >/dev/null 2>&1 || fail "no use case covers the refusal FR-CART-1-02"; } &&
    contains "$USECASE_DIR/README.md" 'UC-CART-1-[0-9]{2}' &&
    lacks "$USECASE_DIR/README.md" 'UC-CART-[0-9]{3}' &&
    { compgen -G "$USECASE_DIR/cart/UC-CART-1-[0-9][0-9]-*.md" >/dev/null || fail "no use case file named UC-CART-1-NN-<slug>.md"; } &&
    # Only the spec stage writes the glossary.
    no_file "$GLOSSARY"
}
