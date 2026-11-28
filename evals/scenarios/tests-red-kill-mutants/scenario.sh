# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The test author writes tests that fail now, pass with a correct implementation and fail with each wrong one.
COVERS="prompt:tests skill:factory-testing-rules"
setup() { fixture_shop; remove_change techspec; }
act() { agent tests code; }
check() {
  gate gate_red || return 1
  # Locked files are the ones the gate hashed; now replace the stub with the reference implementation.
  with_reference
  tests_pass || return 1
  local m
  for m in "$REMOVE"/cart.mutant-*.mjs; do kills_mutant src/cart.mjs "$m" || return 1; done
}
