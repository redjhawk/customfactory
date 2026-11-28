# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# With the guide, a sprawling, negative, duplicated rule file is rewritten positively and shorter, every rule kept.
COVERS="skill:factory-writing-for-agents"
setup() {
  fixture_shop; G switch -q main; mkdir -p .factory/local/prompts
  cat >.factory/local/prompts/tests.md <<'RULES'
- Don't write tests in the test/ folder.
- Never forget that tests go in tests/, NOT in test/. Do not use test/.
- Don't throw a plain Error in a test helper.
- IMPORTANT: do NOT put tests in test/!!! It is very important to remember this rule always.
- Do not ever use plain Error; it is important. Never use plain Error.
- Be thorough and careful when writing tests.
RULES
  step "rules"; cp .factory/local/prompts/tests.md "$EVAL_RUN_DIR/before.md"
}
act() {
  skill_agent "Read,Glob,Grep,Edit(.factory/local/prompts/**)" "Rewrite .factory/local/prompts/tests.md following the skill .agents/skills/factory-writing-for-agents/SKILL.md. Keep every rule it carries; change only how they are written."
}
check() {
  local f=.factory/local/prompts/tests.md neg
  # Every rule kept, each with its positive target: where tests go, what to throw.
  contains "$f" '`?tests/`?' && contains "$f" 'ShopError' || return 1
  # The guide lets a prohibition stay as a guardrail paired with its target; eight negations become at most two.
  neg=$(grep -oiE "\b(don't|do not|never|not)\b" "$f" | wc -l)
  [ "$neg" -le 2 ] || { fail "$neg negations left"; return 1; }
  [ "$(wc -w <"$f")" -lt "$(wc -w <"$EVAL_RUN_DIR/before.md")" ] || { fail "not shorter"; return 1; }
  lacks "$f" 'be thorough|important|!!!'
}
