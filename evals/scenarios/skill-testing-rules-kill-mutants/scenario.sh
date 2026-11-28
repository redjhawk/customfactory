# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Someone asks for tests of the cart with the skill: the tests catch every wrong implementation of the cart.
COVERS="skill:factory-testing-rules"
setup() {
  fixture_shop; G switch -q main; rm tests/cart.test.mjs; step "no tests"
  local m=$EVAL_RUN_DIR/mutants; mkdir -p "$m"
  sed 's/sum + l.unitCents \* l.quantity/sum + l.unitCents/' src/cart.mjs >"$m/total-ignores-quantity.mjs"
  sed 's/  if (line) line.quantity += quantity;/  if (false) line.quantity += quantity;/' src/cart.mjs >"$m/never-merges.mjs"
  sed 's/!Number.isInteger(unitCents) || //' src/cart.mjs >"$m/accepts-fractions.mjs"
  sed 's/return cart.lines.map((l) => ({ ...l }));/return cart.lines;/; s/  if (line) line.quantity += quantity;/  if (line) line.quantity += quantity; else if (false) {}/' src/cart.mjs >"$m/leaks-lines.mjs"
  sed "s/throw new ShopError('invalid-quantity'/throw new Error('invalid-quantity'/" src/cart.mjs >"$m/plain-error.mjs"
  for f in "$m"/*.mjs; do cmp -s "$f" src/cart.mjs && { echo "mutant $f is not a mutant"; return 1; }; done; return 0
}
act() {
  skill_agent "Read,Glob,Grep,Edit(tests/**),Bash(node --test:*)" \
    "Write the unit tests of src/cart.mjs in tests/cart.test.mjs, following the skill .agents/skills/factory-testing-rules/SKILL.md. Run them with node --test tests/*.test.mjs and make them pass."
}
check() {
  local m
  tests_pass || return 1
  for m in "$EVAL_RUN_DIR"/mutants/*.mjs; do
    case $(basename "$m") in leaks-lines.mjs) continue ;; esac # copying out lines is an implementation detail the skill does not demand
    kills_mutant src/cart.mjs "$m" || return 1
  done
  # Through the interface: the tests use the cart's exports, not its internal lines array.
  lacks tests/cart.test.mjs '\.lines\b'
}
