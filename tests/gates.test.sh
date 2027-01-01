#!/usr/bin/env bash
# Tests of lib.sh and gates.sh on a throw-away repository with an origin. Offline: no GitHub, no Claude.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '       got: %s\n' "$2"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "$2"; fi; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
nope() { ! "$@"; }
G() { git -c user.name=t -c user.email=t@t "$@"; }

# A repository with the factory installed and a change branch.
git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R"; cd "$R"
G init -q -b main
mkdir -p .agents/skills/team-style docs/specifications/cart src
printf -- '---\nname: team-style\ndescription: "Our style rules."\n---\nTabs.\n' >.agents/skills/team-style/SKILL.md
mkdir -p .agents/skills/grill-me .agents/skills/noisy
printf -- '---\nname: grill-me\ndescription: Interview the user.\ndisable-model-invocation: true\n---\nAsk.\n' >.agents/skills/grill-me/SKILL.md
printf -- '---\nname: noisy\ndescription: Not for this project.\n---\nX.\n' >.agents/skills/noisy/SKILL.md
printf '| FR-CART-001 | existing |\n' >docs/specifications/cart/functional.md
echo 'export const a = 1' >src/a.ts
G add -A; G commit -q -m init; G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_PATHS=("src/**" "tests/**")
FACTORY_CODE_COMMANDS=("Bash(npm test:*)")
FACTORY_SKILL_EXCLUDE="noisy"
project_tests() { [ ! -f FAIL ]; }
EOF
mkdir -p .factory/local/prompts; echo "Always cite the ticket." >.factory/local/prompts/spec.md
G add -A; G commit -q -m factory; G push -q origin main
G switch -q -c ai-dev/issue-7

FACTORY_BIN=$R/.factory/core/bin
# shellcheck source=../core/bin/lib.sh
source "$FACTORY_BIN/lib.sh"
load_config
# shellcheck source=../core/bin/gates.sh
source "$FACTORY_BIN/gates.sh"
# shellcheck disable=SC2034 # ISSUE is read by the gates
ISSUE=7 CHANGE_DIR=docs/changes/2026-11-27-1200-issue-7-x; mkdir -p "$CHANGE_DIR"

echo "configuration"
eq "defaults fill what config.sh leaves out" "$FACTORY_DOCS $FACTORY_SMALL_LABEL" "docs factory:small"
eq "TC-021 load_config gives FACTORY_LABEL no default" "${FACTORY_LABEL-unset}" "unset"
check "verify is disabled without project_start" nope verify_enabled

echo "project skills"
skills=$(project_skills)
check "the project's skills are listed with their description" grep -qF '`.agents/skills/team-style/SKILL.md`: Our style rules.' <<<"$skills"
check "the factory's own skills are listed apart" nope grep -q factory- <<<"$skills"
check "user-invoked skills are left out: an unattended stage cannot follow them" nope grep -q grill-me <<<"$skills"
check "FACTORY_SKILL_EXCLUDE leaves a skill out" nope grep -q noisy <<<"$skills"
eq "and both are known, with the reason" "$(all_skills | awk -F'\t' '$3 != "" {print $2 ":" $3}' | sort | tr '\n' ' ')" "grill-me:user-invoked noisy:FACTORY_SKILL_EXCLUDE "
check "a small change skips the use cases" env SMALL_CHANGE=1 bash -c 'source "$0"/core/bin/lib.sh; FACTORY_SKIP_STAGES=; FACTORY_COMPONENTS=(); stage_skipped usecases' "$ROOT"
check "and the technical specification" env SMALL_CHANGE=1 bash -c 'source "$0"/core/bin/lib.sh; FACTORY_SKIP_STAGES=; FACTORY_COMPONENTS=(); stage_skipped techspec' "$ROOT"
check "but keeps it with components, which it binds the change to" nope env SMALL_CHANGE=1 bash -c 'source "$0"/core/bin/lib.sh; FACTORY_SKIP_STAGES=; FACTORY_COMPONENTS=("a=a/"); stage_skipped techspec' "$ROOT"
check "and keeps the test cases" nope env SMALL_CHANGE=1 bash -c 'source "$0"/core/bin/lib.sh; FACTORY_SKIP_STAGES=; stage_skipped testcases' "$ROOT"
check "an ordinary change skips nothing" nope env SMALL_CHANGE=0 bash -c 'source "$0"/core/bin/lib.sh; FACTORY_SKIP_STAGES=; stage_skipped usecases' "$ROOT"
check "an agent whose mistakes nothing checks runs on Opus by default" test "$(FACTORY_MODEL='' model_for implement)" = claude-opus-5-5
check "an agent whose work a gate or another agent checks runs on Sonnet by default" test "$(FACTORY_MODEL='' model_for usecases)" = claude-sonnet-5-5
check "every agent has a default model" test "$(for a in $EFFORT_AGENTS; do [ -n "${DEFAULT_MODELS[$a]:-}" ] || echo "$a"; done)" = ""
check "FACTORY_MODEL sets the model of every agent" test "$(FACTORY_MODEL=m1 model_for implement)" = m1
check "FACTORY_MODEL_<AGENT> overrides it for one agent" test "$(FACTORY_MODEL=m1 FACTORY_MODEL_REVIEW_STANDARDS=m2 model_for review-standards)" = m2
check "and only for that agent" test "$(FACTORY_MODEL=m1 FACTORY_MODEL_REVIEW_STANDARDS=m2 model_for review-spec)" = m1
check "a model variable that names no agent stops the run" nope env FACTORY_MODEL_IMPLEMENTS=x bash -c "source '$ROOT/core/bin/lib.sh'; check_models"
check "a model variable that names an agent passes" env FACTORY_MODEL_IMPLEMENT=x bash -c "source '$ROOT/core/bin/lib.sh'; check_models"
check "an agent is told the commands its Bash runs" grep -qF 'one of `git diff`, `npm test`, and one per call' <<<"$(bash_rules 'Read,Bash(git diff:*),Bash(npm test:*)')"
check "and an agent without Bash that it has none" grep -qF 'you have no Bash tool' <<<"$(bash_rules 'Read,Glob,Grep')"
check "an agent is given only its profile's tools, Write with Edit" test "$(tool_names 'Read,Glob,Grep,Edit(docs/**),Edit(src/**),Bash(npm test:*),Bash(git diff:*)')" = "Read,Glob,Grep,Edit,Write,Bash"
check "a read-only profile gets no tool that writes" test "$(tool_names 'Read,Glob,Grep')" = "Read,Glob,Grep"
check "the prompt cache of an agent lasts 5 minutes by default" test "$PROMPT_CACHE_TTL" = 5m
check "the run context names the test files that lock" grep -qF 'Test files: the paths that match the extended regex' <<<"$(ISSUE=7 run_context)"

echo "prompts"
p=$(stage_prompt spec)
check "a local addition extends the stage prompt" grep -q 'Always cite the ticket.' <<<"$p"
check "the core prompt is still there" grep -q 'Functional specifier' <<<"$p"
check "other stages do not get it" nope grep -q 'Always cite' <<<"$(stage_prompt tests)"

echo "tool profiles"
eq "code agents edit only the configured paths" "$(tools_for code | tr ',' '\n' | grep '^Edit' | tr '\n' ' ')" \
  "Edit(docs/specifications/**) Edit(src/**) Edit(tests/**) Edit($CHANGE_DIR/**) "
eq "code agents run only the configured commands" "$(tools_for code | tr ',' '\n' | grep '^Bash' | grep -v '^Bash(git \|^Bash(date' | tr '\n' ' ')" "Bash(npm test:*) "
check "only the spec stage may write the glossary and the decisions" nope grep -q 'GLOSSARY' <<<"$(denied_for spec)"
eq "the other stages are denied them" "$(denied_for docs | tr ',' '\n' | grep '^Edit' | tr '\n' ' ')" "Edit(docs/GLOSSARY.md) Edit(docs/adr/**) "
for p in spec docs code review verify merge; do
  check "$p agents cannot read the environment of processes or the logins on the runner" \
    grep -qF 'Read(//proc/**),Read(//sys/**),Read(~/.config/gh/**),Read(~/.git-credentials),Read(~/.claude/**)' <<<"$(denied_for "$p")"
done

echo "merge conflicts in single-writer files"
# shellcheck disable=SC2034 # read by tools_for
MERGE_FILES="docs/GLOSSARY.md src/a.ts"
check "the merge agent may resolve a conflict in the glossary" grep -qF 'Edit(docs/GLOSSARY.md)' <<<"$(tools_for merge)"
check "it is not denied it" nope grep -q 'GLOSSARY' <<<"$(denied_for merge)"
unset MERGE_FILES

echo "refused tool calls"
mkdir -p "$WORK/logs"; LOG_DIR=$WORK/logs
printf 'Done.\n\n## Permission denials\n- Write: {"file_path":"/abs/docs/x.md"}\n- Bash: {"command":"cd docs"}\n' >"$LOG_DIR/usecases.log"
eq "a retry is told which calls were refused" "$(refused_calls usecases | tr '\n' '|')" '- Write: {"file_path":"/abs/docs/x.md"}|- Bash: {"command":"cd docs"}|'
eq "nothing when nothing was refused" "$(refused_calls absent)" ""

echo "account limits"
while IFS=$'\t' read -r provider _ example; do
  printf '%s\n' "$example" >"$LOG_DIR/limited.log"
  rc=0; out=$( (die_if_usage_limit limited) 2>&1 ) || rc=$?
  if [ "$rc" = 1 ] && grep -q 'usage limit' <<<"$out"; then ok "$provider: a usage limit"; else ko "$provider: a usage limit" "$out"; fi
done < <(grep -v '^#' "$FACTORY_BIN/../limits.tsv")
for msg in "Error: Reached max turns (150)" "cargo test: 3 tests failed"; do
  printf '%s\n' "$msg" >"$LOG_DIR/failed.log"
  rc=0; ( die_if_usage_limit failed ) >/dev/null 2>&1 || rc=$?
  eq "\"$msg\" is not a usage limit" "$rc" 0
done
printf 'my-gateway: budget spent\n' >"$LOG_DIR/gateway.log"
rc=0; ( FACTORY_LIMIT_PATTERN='budget spent' die_if_usage_limit gateway ) >/dev/null 2>&1 || rc=$?
eq "FACTORY_LIMIT_PATTERN adds a pattern" "$rc" 1

echo "a minimal config.sh, under set -euo pipefail as factory.sh runs"
M=$WORK/minimal; mkdir -p "$M/.factory" "$M/.agents/skills/team-style"
printf -- '---\nname: team-style\ndescription: Our style.\n---\nTabs.\n' >"$M/.agents/skills/team-style/SKILL.md"
echo 'project_tests() { true; }' >"$M/.factory/config.sh"
out=$(cd "$M" && FACTORY_HOME="$M/.factory" FACTORY_BIN="$FACTORY_BIN" bash -c 'set -euo pipefail
  source "$FACTORY_BIN/lib.sh"; load_config; source "$FACTORY_BIN/gates.sh"
  ISSUE=1 CHANGE_DIR=docs/changes/x
  for p in spec docs code review verify merge; do tools_for "$p" >/dev/null; denied_for "$p" >/dev/null; done
  run_context' 2>&1) || true
check "no setting is read before it has a value" nope grep -q 'unbound variable' <<<"$out"
check "the project's skills reach the run context" grep -qF '.agents/skills/team-style/SKILL.md' <<<"$out"

echo "single writer"
G commit -q --allow-empty -m base
echo "**Cart**: a basket" >docs/GLOSSARY.md; mkdir -p docs/adr; echo x >docs/adr/0001-x.md
restore_single_writer 2>/dev/null
check "a glossary or decision written by another stage is put back" test ! -e docs/GLOSSARY.md -a ! -e docs/adr/0001-x.md

echo "sensitive paths"
for p in .github/workflows/x.yml .factory/core/bin/lib.sh .agents/skills/team-style/SKILL.md AGENTS.md CLAUDE.md package.json go.sum .claude/settings.json; do
  check "$p is sensitive" is_sensitive "$p"
done
check "src/a.ts is not sensitive" nope is_sensitive src/a.ts

echo "requirements and gates"
printf '| FR-CART-001 | existing, reworded |\n| FR-CART-002 | new, see FR-USER-009 |\n' >docs/specifications/cart/functional.md
eq "defined and modified requirements, not cross-references" "$(requirement_ids | tr '\n' ' ')" "FR-CART-001 FR-CART-002 "
check "gate_spec passes" gate_spec
printf '| TC-001 | FR-CART-001 |\n' >"$CHANGE_DIR/testcases.md"
eq "gate_testcases names the uncovered requirement" "$(gate_testcases)" "requirement FR-CART-002 has no test case"
printf '| TC-001 | FR-CART-001 |\n| TC-002 | FR-CART-002 |\n' >"$CHANGE_DIR/testcases.md"
check "gate_testcases passes when all are covered" gate_testcases
echo 'test("TC-001 adds", () => {}); test("TC-002 removes", () => {})' >src/cart.test.ts
touch FAIL
check "gate_red locks the tests when the suite fails" gate_red
check "tests.lock lists the new test" grep -q 'src/cart.test.ts' "$CHANGE_DIR/tests.lock"
rm FAIL
eq "gate_red refuses tests that already pass" "$(gate_red | tail -1)" "the tests pass before implementing: they do not test the new behaviour"
local_gate_spec() { echo "local rule failed"; return 1; }
eq "a local gate makes a gate stricter" "$(run_gate gate_spec)" "local rule failed"
unset -f local_gate_spec

echo "one-way doors"
G add -A; G commit -q -m change
mkdir -p db/migrations; echo 'CREATE TABLE cart (id int);' >db/migrations/001.sql
echo '// drop table in a test is fine: DROP TABLE x' >src/x.test.ts
G add -A; G commit -q -m migration
oneway=$(one_way_changes)
check "a migration path is a one-way door" grep -qx 'db/migrations/001.sql (path)' <<<"$oneway"
check "schema statements are found by content" grep -qx 'db/migrations/001.sql (content)' <<<"$oneway"
check "test files are not one-way doors" nope grep -q x.test.ts <<<"$oneway"

echo "reviews and triage"
echo '[{"file":"a","line":1,"category":"spec","body":"x","axis":"spec"}]' >"$WORK/s.json"
echo '[{"file":"b","line":2,"category":"nit","body":"y","axis":"standards"},{"file":"c","line":3,"category":"nit","body":"z","axis":"standards"}]' >"$WORK/q.json"
merge_reviews 4 "$WORK/r.json" "$WORK/s.json" "$WORK/q.json"
eq "findings of both axes get unique ids" "$(jq -r '[.[] | .id + ":" + .axis] | join(" ")' "$WORK/r.json")" "R4-01:spec R4-02:standards R4-03:standards"
good='[{"id":"R4-01","blocking":true,"fix":"code","reason":"r"},{"id":"R4-02","blocking":false,"reason":"r","followup":"note","todo":"t"},{"id":"R4-03","blocking":false,"reason":"r","followup":"issue","consequence":"c","title":"t","todo":"t"}]'
echo "$good" >"$WORK/t.json"; check "a complete triage is valid" validate_triage "$WORK/r.json" "$WORK/t.json"
jq '.[2].consequence = ""' <<<"$good" >"$WORK/t.json"
check "an issue without a named consequence is refused" nope validate_triage "$WORK/r.json" "$WORK/t.json"
jq 'del(.[0].fix)' <<<"$good" >"$WORK/t.json"
check "a blocking finding without who fixes it is refused" nope validate_triage "$WORK/r.json" "$WORK/t.json"
jq 'del(.[1])' <<<"$good" >"$WORK/t.json"
check "a missing decision is refused" nope validate_triage "$WORK/r.json" "$WORK/t.json"

echo "verify report"
echo '{"steps":[{"step":"add","status":"pass"}],"findings":[{"blocking":false,"body":"slow"}]}' >"$CHANGE_DIR/verify.json"
check "a passing feature path passes" gate_verify
echo '{"steps":[{"step":"add","status":"fail"}],"findings":[]}' >"$CHANGE_DIR/verify.json"
check "a failed step fails" nope gate_verify

echo "effort"
E() { env -u FACTORY_EFFORT "$@" bash -c "source '$ROOT/core/bin/lib.sh' 2>/dev/null; $LAST"; }
LAST='effort_for implement'; eq "medium by default" "$(E)" medium
eq "the global setting applies to every agent" "$(E FACTORY_EFFORT=high)" high
LAST='effort_for review-spec'; eq "an agent's own setting wins, named with _ for -" "$(E FACTORY_EFFORT=low FACTORY_EFFORT_REVIEW_SPEC=max)" max
LAST='effort_for triage'; eq "and changes no other agent" "$(E FACTORY_EFFORT=low FACTORY_EFFORT_REVIEW_SPEC=max)" low
eq "an empty value is unset (a missing repository variable)" "$(E FACTORY_EFFORT= FACTORY_EFFORT_TRIAGE=)" medium
LAST='check_efforts'
check "valid settings pass" E FACTORY_EFFORT=xhigh FACTORY_EFFORT_IMPLEMENT=high FACTORY_EFFORT_REPAIR=low
check "an unknown level is refused" nope E FACTORY_EFFORT=extreme
eq "and named" "$(E FACTORY_EFFORT_TESTS=hihg)" "FACTORY_EFFORT_TESTS=hihg is not an effort level (low medium high xhigh max)"
check "a variable that names no agent is refused" nope E FACTORY_EFFORT_IMPLEMENTS=high

echo "sub-issues"
mkdir -p "$WORK/ghbin"
cat >"$WORK/ghbin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >>"$GHSUB"
case "$*" in
  "api repos/{owner}/{repo}/issues/15 -q .id") echo 9915 ;;
  "api repos/{owner}/{repo}/issues/99 -q .id") exit 1 ;;
  "api repos/{owner}/{repo}/issues/11/parent -q .number") echo 10 ;;
  "api repos/{owner}/{repo}/issues/12/parent -q .number") echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
esac
STUB
chmod +x "$WORK/ghbin/gh"; export GHSUB=$WORK/ghsub.log
check "a task becomes a sub-issue of its use case" env PATH="$WORK/ghbin:$PATH" bash -c "source '$ROOT/core/bin/lib.sh' 2>/dev/null; link_sub_issue 11 15"
check "by the issue's id, not its number" grep -qF 'gh api -X POST repos/{owner}/{repo}/issues/11/sub_issues -F sub_issue_id=9915' "$GHSUB"
eq "a task of a use case names its request and its use case" "$(PATH="$WORK/ghbin:$PATH" bash -c "source '$ROOT/core/bin/lib.sh' 2>/dev/null; origin_prefix 11")" "[#10 › #11]"
eq "a task of an issue without a parent names that issue" "$(PATH="$WORK/ghbin:$PATH" bash -c "source '$ROOT/core/bin/lib.sh' 2>/dev/null; origin_prefix 12")" "[#12]"
check "an issue that cannot be read is not linked" nope env PATH="$WORK/ghbin:$PATH" bash -c "source '$ROOT/core/bin/lib.sh' 2>/dev/null; link_sub_issue 11 99"

echo "migrate titles"
# #10 request; #11 use case under it; #15 task under #11; #16 a 0.2 follow-up of #11, not a sub-issue;
# #17 already prefixed; #18 a base bug, no parent; #19 a use case without a request, #20 its task.
mkdir -p "$WORK/migbin"
cat >"$WORK/migbin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >>"$GHMIG"
case "$*" in
  "issue list --state open --limit 1000 --json number,title -q "*)
    printf '10\tDiscount codes\n11\tApply a discount code\n15\tRound down\n16\tName it better\n17\t[#10] Done already\n18\tTests fail on main (blocks #11)\n20\tA task\n' ;;
  "issue view 16 --json body -q .body") printf 'name it better\n\nFrom review finding R1-01 on #12 (`docs/changes/2026-11-28-1200-issue-11-apply/followups.md`).\n' ;;
  "issue view "*) echo "a body" ;;
  "api repos/{owner}/{repo}/issues/11/parent -q .number") echo 10 ;;
  "api repos/{owner}/{repo}/issues/15/parent -q .number") echo 11 ;;
  "api repos/{owner}/{repo}/issues/20/parent -q .number") echo 19 ;;
  "api repos/{owner}/{repo}/issues/16 -q .id") echo 9916 ;;
  "api repos/{owner}/{repo}/issues/"*"/parent -q .number") echo '{"message":"Not Found"}'; exit 1 ;;
esac
STUB
chmod +x "$WORK/migbin/gh"; export GHMIG=$WORK/ghmig.log
plan=$(PATH="$WORK/migbin:$PATH" "$ROOT/core/bin/migrate.sh" titles 2>&1)
check "a use case gets its request" grep -qF '→ [#10] Apply a discount code' <<<"$plan"
check "a task gets its request and use case" grep -qF '→ [#10 › #11] Round down' <<<"$plan"
check "a 0.2 follow-up is found through its change folder, and linked" grep -qF '→ [#10 › #11] Name it better (and a sub-issue of #11)' <<<"$plan"
check "a task of a use case without a request gets the use case" grep -qF '→ [#19] A task' <<<"$plan"
check "a request, a base bug and a prefixed title are left alone" nope grep -qE '^#(10|17|18):' <<<"$plan"
check "the plan changes nothing" nope grep -q 'issue edit' "$GHMIG"
eq "and counts" "$(tail -1 <<<"$plan")" "4 of 7 issues would be retitled. Run again with --apply to do it."
: >"$GHMIG"; PATH="$WORK/migbin:$PATH" "$ROOT/core/bin/migrate.sh" titles --apply >/dev/null 2>&1
check "--apply retitles" grep -qF 'gh issue edit 15 --title [#10 › #11] Round down' "$GHMIG"
check "and links the follow-up" grep -qF 'issues/11/sub_issues -F sub_issue_id=9916' "$GHMIG"
check "an unknown migration is refused" nope env PATH="$WORK/migbin:$PATH" "$ROOT/core/bin/migrate.sh" labels

echo "the implement gate keeps every requirement of the change (#112)"
# A template repository: the factory installed on main, a specification the change never touches (other), and a suite
# that fails, with a message, while a file FAIL exists. Each case copies it and builds its own change branch.
RT=$WORK/req-template; mkdir -p "$RT/src" "$RT/docs/specifications/other"
git init -q --bare "$WORK/req-origin.git"
(
  cd "$RT"
  G init -q -b main
  printf -- '# Other\n\n- FR-OTHER-001: Untouched by the change.\n' >docs/specifications/other/functional.md
  echo 'export const a = 1' >src/a.ts
  G add -A; G commit -q -m init; G remote add origin "$WORK/req-origin.git"; G push -q origin main
  "$ROOT/install.sh" --from "$ROOT" --target "$RT" >/dev/null
  cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_PATHS=("src/**")
project_tests() { if [ -f FAIL ]; then echo "suite: 1 test failed (src/a.test.ts)"; return 1; fi; }
EOF
  G add -A; G commit -q -m factory; G push -q origin main
)
REQ_CHANGE=docs/changes/2026-12-28-0600-issue-7-cart
REQ_FUNCTIONAL=$'# Cart\n\n- FR-CART-001: Add an item.\n- FR-CART-002: Remove an item.\n'
REQ_TECHNICAL=$'# Cart: technical specification\n\nFiles: src/store.ts.\n\n- TS-CART-005: Store items in memory.\n- TS-CART-006: Log with pino.\n'
FUN=docs/specifications/cart/functional.md TECH=docs/specifications/cart/technical.md
# req_case <name> [functional] [technical] [owner edit]: a copy of the template on ai-dev/issue-7 with the change's
# specifications committed (functional "-": the change writes a use case and no specification), the owner's edit
# committed when given, then the TDD red commit, i.e. the state when the implement stage starts. Prints its folder.
req_case() {
  local d=$WORK/req-$1
  cp -a "$RT" "$d"
  (
    cd "$d"
    G switch -q -c ai-dev/issue-7
    if [ "${2-}" = - ]; then
      mkdir -p docs/use-cases/cart; echo "UC-CART-001 covers FR-CART-001" >docs/use-cases/cart/UC-CART-001-add.md
    else
      mkdir -p docs/specifications/cart
      printf '%s' "${2:-$REQ_FUNCTIONAL}" >"$FUN"; printf '%s' "${3:-$REQ_TECHNICAL}" >"$TECH"
    fi
    G add -A; G commit -q -m "docs(spec): functional specification for #7"
    if [ -n "${4:-}" ]; then "$4"; G add -A; G commit -q -m "the owner edits the specifications of #7"; fi
    mkdir -p "$REQ_CHANGE"; echo "Specifications only in this fixture." >"$REQ_CHANGE/no-tests.md"
    G add -A; G commit -q -m "test: failing tests for #7 (TDD red)"
  )
  echo "$d"
}
# in_case <folder> <command>...: what the developer does in that case's working tree.
in_case() { local d=$1; shift; (cd "$d" && "$@"); }
drop_line() { sed -i "/$2/d" "$1"; }                  # drop_line <file> <ID>: the requirement line is deleted
set_line() { NEW=$3 awk -v id="$2" 'index($0, id) {print ENVIRON["NEW"]; next} {print}' "$1" >"$1.new" && mv "$1.new" "$1"; } # set_line <file> <ID> <new line>
# req_gate <folder> [NAME=value]...: the implement gate there, as the implement stage runs it (run_gate gate_green), in
# a fresh shell under set -euo pipefail like factory.sh, with those variables set; prints its output, then rc=<status>.
req_gate() {
  (cd "$1" && env -u FACTORY_HOME "${@:2}" bash -c 'set -euo pipefail
    FACTORY_BIN=$PWD/.factory/core/bin; source "$FACTORY_BIN/lib.sh"; load_config; source "$FACTORY_BIN/gates.sh"
    ISSUE=7 CHANGE_DIR=$1; rc=0; run_gate gate_green 2>&1 || rc=$?; echo "rc=$rc"' _ "$REQ_CHANGE")
}
req_lines() { grep '^requirement ' <<<"$1" | sort || true; }   # the gate's per-requirement lines, sorted
failed() { ! grep -qx 'rc=0' <<<"$1"; }
fails_with() { failed "$1" && grep -qxF -- "$2" <<<"$1"; }                    # fails_with <output> <exact line>
fails_naming_only() { failed "$1" && [ "$(req_lines "$1")" = "$2" ]; }       # fails_naming_only <output> <sorted lines>
passes_clean() { grep -qx 'rc=0' <<<"$1" && [ -z "$(req_lines "$1")" ]; }

d=$(req_case tc014); in_case "$d" drop_line "$TECH" TS-CART-006; out=$(req_gate "$d")
check "TC-014 a deleted requirement fails the gate though the suite passes, naming it" \
  fails_with "$out" "requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md"
check "TC-014 and says that only the owner removes or changes a requirement" grep -qiF 'only the owner removes or changes a requirement' <<<"$out"

k=0
for v in '- TS-CART-006:' '- **TS-CART-006**:' '| TS-CART-006 | |' '# TS-CART-006' '* TS-CART-006: ``' '- TS-CART-006   '; do
  k=$((k + 1)); d=$(req_case "tc015-$k"); in_case "$d" set_line "$TECH" TS-CART-006 "$v"; out=$(req_gate "$d")
  check "TC-015 the line rewritten to '$v' fails the gate as emptied" \
    fails_with "$out" "requirement TS-CART-006 was emptied in docs/specifications/cart/technical.md"
done

d=$(req_case tc016); in_case "$d" drop_line "$FUN" FR-CART-002; in_case "$d" drop_line "$TECH" TS-CART-006; out=$(req_gate "$d")
check "TC-016 two deleted requirements give one line each, naming each one's file" fails_naming_only "$out" \
  "requirement FR-CART-002 was deleted from docs/specifications/cart/functional.md
requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md"
d=$(req_case tc016-mixed); in_case "$d" drop_line "$FUN" FR-CART-002; in_case "$d" set_line "$TECH" TS-CART-006 '- TS-CART-006:'; out=$(req_gate "$d")
check "TC-016 a deleted and an emptied requirement give a was-deleted and a was-emptied line" fails_naming_only "$out" \
  "requirement FR-CART-002 was deleted from docs/specifications/cart/functional.md
requirement TS-CART-006 was emptied in docs/specifications/cart/technical.md"

d=$(req_case tc017); in_case "$d" drop_line "$TECH" TS-CART-006; in_case "$d" touch FAIL; out=$(req_gate "$d")
check "TC-017 with the suite failing too, the output has both the suite failure and the requirement line" bash -c '
  ! grep -qx "rc=0" <<<"$1" && grep -qF "suite: 1 test failed" <<<"$1" &&
  grep -qxF "requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md" <<<"$1"' _ "$out"

d=$(req_case tc018); in_case "$d" rm "$TECH"; out=$(req_gate "$d")
check "TC-018 a deleted technical specification names each of its requirements as deleted from it" fails_naming_only "$out" \
  "requirement TS-CART-005 was deleted from docs/specifications/cart/technical.md
requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md"

for form in '| FR-CART-001 | Add an item. |' '* FR-CART-001: Add an item.' '- **FR-CART-001**: Add an item.' '### FR-CART-001: Add an item.'; do
  k=$((k + 1)); d=$(req_case "tc019-$k" "$(printf '# Cart\n\n%s\n- FR-CART-002: Remove an item.\n' "$form")")
  in_case "$d" drop_line "$FUN" FR-CART-001; out=$(req_gate "$d")
  check "TC-019 deleting the requirement line '$form' fails the gate, naming it" \
    fails_with "$out" "requirement FR-CART-001 was deleted from docs/specifications/cart/functional.md"
done

d=$(req_case tc022)
in_case "$d" set_line "$TECH" TS-CART-005 '- TS-CART-005: Store items in a Map.'; in_case "$d" set_line "$TECH" 'Files:' 'Files: src/map-store.ts.'
out=$(req_gate "$d")
check "TC-022 a requirement whose text changed, and renamed files, pass the requirement check" passes_clean "$out"

d=$(req_case tc023); in_case "$d" drop_line "$TECH" TS-CART-006
in_case "$d" mkdir -p docs/specifications/logging; printf -- '- TS-CART-006: Log with pino.\n' >"$d/docs/specifications/logging/technical.md"
out=$(req_gate "$d")
check "TC-023 a requirement moved to another technical specification passes" passes_clean "$out"
d=$(req_case tc023-line); in_case "$d" drop_line "$TECH" TS-CART-006; in_case "$d" set_line "$TECH" 'Files:' $'- TS-CART-006: Log with pino.\nFiles: src/store.ts.'
out=$(req_gate "$d")
check "TC-023 a requirement moved to another line of the same file passes" passes_clean "$out"

d=$(req_case tc024)
printf -- '- TS-CART-007: New.\n' >>"$d/$TECH"; printf -- '- FR-CART-003: Clear the cart.\n' >>"$d/$FUN"
out=$(req_gate "$d")
check "TC-024 new requirement lines pass" passes_clean "$out"

owner_removes() { drop_line "$TECH" TS-CART-006; set_line "$TECH" TS-CART-005 '- TS-CART-005:'; }
d=$(req_case tc025 "" "" owner_removes); echo 'export const cart = []' >"$d/src/cart.ts"; out=$(req_gate "$d")
check "TC-025 requirements already deleted or emptied when the stage started are not reported" passes_clean "$out"
d=$(req_case tc026 "" "" owner_removes); in_case "$d" drop_line "$FUN" FR-CART-001; out=$(req_gate "$d")
check "TC-026 an earlier removal does not mask a new one: only the new one is named" fails_naming_only "$out" \
  "requirement FR-CART-001 was deleted from docs/specifications/cart/functional.md"

# The owner's edit committed after the TDD red commit (after a stop, with the base branch unmoved): the implement stage
# starts from that commit (IMPLEMENT_START), so the gate compares with it, and with the test reference when unset.
unset -v IMPLEMENT_START
owner_commits_after_red() { owner_removes; G commit -q -am "the owner edits the specifications of #7 after the TDD red commit"; }
d=$(req_case tc025-after); in_case "$d" owner_commits_after_red; start=$(in_case "$d" git rev-parse HEAD)
echo 'export const cart = []' >"$d/src/cart.ts"
out=$(req_gate "$d" IMPLEMENT_START="$start")
check "TC-025 requirements the owner deleted or emptied after the TDD red commit, before the stage started, are not reported" passes_clean "$out"
out=$(req_gate "$d")
check "TC-025 without IMPLEMENT_START the gate compares with the TDD red commit, so the owner's edit counts as removals" fails_naming_only "$out" \
  "requirement TS-CART-005 was emptied in docs/specifications/cart/technical.md
requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md"
d=$(req_case tc026-after); in_case "$d" owner_commits_after_red; start=$(in_case "$d" git rev-parse HEAD)
in_case "$d" drop_line "$FUN" FR-CART-001; out=$(req_gate "$d" IMPLEMENT_START="$start")
check "TC-026 the owner's removal after the TDD red commit does not mask a new one: only the new one is named" fails_naming_only "$out" \
  "requirement FR-CART-001 was deleted from docs/specifications/cart/functional.md"

d=$(req_case tc027 -); echo 'export const cart = []' >"$d/src/cart.ts"; out=$(req_gate "$d")
check "TC-027 a change without a specification passes and prints nothing about requirements" \
  bash -c 'grep -qx "rc=0" <<<"$1" && ! grep -qi requirement <<<"$1"' _ "$out"
d=$(req_case tc027-other); in_case "$d" drop_line docs/specifications/other/functional.md FR-OTHER-001; out=$(req_gate "$d")
check "TC-027 a requirement of a specification the change did not touch is not checked" passes_clean "$out"

echo "the red gate and the test cases checked by review (#272)"
# red_case <name> <testcases.md> [test file] [no-tests]: a copy of the template on ai-dev/issue-7 with that testcases.md,
# src/cart.test.ts holding the test file when given, no-tests.md when the fourth argument is set, and a failing suite
# (a red phase). Runs the red gate there as the tests stage does (run_gate gate_red), in a fresh shell under
# set -euo pipefail like factory.sh; prints its output, then rc=<status>.
red_case() {
  local d=$WORK/red-$1
  cp -a "$RT" "$d"
  (
    cd "$d"
    G switch -q -c ai-dev/issue-7
    mkdir -p "$REQ_CHANGE"; printf '%s' "$2" >"$REQ_CHANGE/testcases.md"
    [ -z "${3:-}" ] || printf '%s\n' "$3" >src/cart.test.ts
    [ -z "${4:-}" ] || echo "Only prose changes." >"$REQ_CHANGE/no-tests.md"
    touch FAIL
    env -u FACTORY_HOME bash -c 'set -euo pipefail
      FACTORY_BIN=$PWD/.factory/core/bin; source "$FACTORY_BIN/lib.sh"; load_config; source "$FACTORY_BIN/gates.sh"
      ISSUE=7 CHANGE_DIR=$1; rc=0; run_gate gate_red 2>&1 || rc=$?; echo "rc=$rc"' _ "$REQ_CHANGE"
  )
}
unreferenced() { grep 'not referenced' <<<"$1" || true; }   # the gate's lines for unreferenced cases
red_passes() { grep -qx 'rc=0' <<<"$1" && grep -qxF 'red confirmed; tests locked in tests.lock' <<<"$1"; }
CASES_INTRO=$'# Test cases\n\nMarker: a case line `Checked by: review` means review checks it and no test must reference it.\n\n'

cases=$CASES_INTRO$'### TC-002 Adds an item\n- Covers: FR-CART-001\n- Then: the cart holds the item.\n\n'
cases+=$'### TC-001 The guide describes the cart\n- Covers: FR-CART-001\n- Checked by: review\n- Then: the guide says how to add an item.\n\n'
cases+=$'### TC-003 Removes an item\n- Covers: FR-CART-002\n- Then: the cart is empty.\n'
out=$(red_case tc272-001 "$cases" 'test("TC-002 adds", () => {}); test("TC-003 removes", () => {})')
check "#272 TC-001 a case marked Checked by: review in the middle of testcases.md, referenced by no test, passes the red gate" red_passes "$out"
check "#272 TC-001 and the gate's output names neither that case nor any unreferenced case" \
  bash -c '! grep -q "TC-001" <<<"$1" && ! grep -q "not referenced" <<<"$1"' _ "$out"

cases=$CASES_INTRO$'### TC-001 The guide describes the cart\n- Checked by: review\n- Then: the guide says how to add an item.\n\n'
cases+=$'### TC-002 Adds an item\n- Then: the cart holds the item.\n\n### TC-003 Removes an item\n- Then: the cart is empty.\n'
out=$(red_case tc272-002 "$cases" 'test("TC-002 adds", () => {})')
check "#272 TC-002 an unmarked case referenced by no test still fails the red gate" failed "$out"
eq "#272 TC-002 and it is the only case named, with the gate's message" "$(unreferenced "$out")" \
  "test case TC-003 is not referenced by any changed test"

cases=$CASES_INTRO$'### TC-001 The guide describes the cart\n- Checked by: review\n- Then: the guide says how to add an item.\n\n'
cases+=$'### TC-002 Adds an item\n- Then: the cart holds the item.\n\n'
cases+=$'### TC-003 Explains the cart\n- Then: the text is checked by review, as the guide says.\n\n'
cases+=$'### TC-004 Lists the items\n- Then: a sentence that says Checked by: review exempts nothing.\n'
out=$(red_case tc272-002-prose "$cases" 'test("TC-001 guide", () => {}); test("TC-002 adds", () => {})')
eq "#272 TC-002 the phrase in a case's prose exempts nothing, and a marked case a test references is accepted" "$(unreferenced "$out")" \
  "test case TC-003 is not referenced by any changed test
test case TC-004 is not referenced by any changed test"

cases=$CASES_INTRO$'### TC-001 The specification names the release\n- Checked by: review\n\n### TC-002 The guide names the release\n- Checked by: review\n'
out=$(red_case tc272-003 "$cases" "" no-tests)
check "#272 TC-003 every case marked, no-tests.md and no test file: the red gate passes, skipping the red phase" \
  bash -c 'grep -qx "rc=0" <<<"$1" && grep -qxF "no-tests.md present: red phase skipped" <<<"$1"' _ "$out"
out=$(red_case tc272-003-none "$cases")
check "#272 TC-003 the same cases without no-tests.md and with no test file fail with no test file changed" \
  bash -c '! grep -qx "rc=0" <<<"$1" && grep -qxF "no test file changed" <<<"$1"' _ "$out"

d=$(req_case tc272-004); out=$(req_gate "$d")
check "#272 TC-004 a documentation-only run (no-tests.md, no tests.lock in the TDD red commit) passes the green gate" \
  bash -c 'grep -qx "rc=0" <<<"$1" && ! grep -q "tests.lock missing" <<<"$1"' _ "$out"
d=$(req_case tc272-004-added); echo 'test("added later", () => {})' >"$d/src/late.test.ts"; out=$(req_gate "$d")
check "#272 TC-004 a test file added after the TDD red commit of a documentation-only run fails the green gate" \
  fails_with "$out" "test files changed after the TDD red commit:"

# TC-005 and TC-006 are in tests/static.test.sh. TC-007 to TC-016 carry `Checked by: review`: the reviewers and the
# evaluation scenarios check them, and no automated test asserts them. Their IDs are named here only for a red gate
# installed before #272, which wants every ID in a changed test: TC-007 TC-008 TC-009 TC-010 TC-011 TC-012 TC-013
# TC-014 TC-015 TC-016.

echo "identifiers numbered by their issue (#273)"
# Fixture mixed: a copy of the template whose main holds the subject CLCHECK with FR-CLCHECK-001 ... FR-CLCHECK-012. Each
# case copies it to a change branch of issue 235 (or another issue) and adds its own lines.
CF=docs/specifications/clcheck/functional.md CT=docs/specifications/clcheck/technical.md
fr() { printf -- '- **%s**: %s\n' "$1" "$2"; } # fr <ID> <text>: a requirement line
MT=$WORK/id-template
cp -a "$RT" "$MT"
(
  cd "$MT"
  mkdir -p docs/specifications/clcheck
  { printf '# Changelog check\n\n'; for n in $(seq -f '%03g' 1 12); do fr "FR-CLCHECK-$n" "Requirement $n."; done; } >"$CF"
  G add -A; G commit -q -m "the subject CLCHECK"; G update-ref refs/remotes/origin/main main
)
id_dir() { printf 'docs/changes/2027-01-01-0000-issue-%s-clcheck' "$1"; } # id_dir <issue>: the change folder
# id_case <name> [issue]: a copy of fixture mixed on ai-dev/issue-<issue> (235 by default), with its change folder. Prints it.
id_case() {
  local d=$WORK/id-$1
  cp -a "$MT" "$d"
  (cd "$d" && G switch -q -c "ai-dev/issue-${2:-235}" && mkdir -p "$(id_dir "${2:-235}")")
  echo "$d"
}
# red_commit <folder>: commits the change's specifications, then no-tests.md as the TDD red commit of #235: the state when
# the implement stage starts.
red_commit() {
  (cd "$1" && G add -A && G commit -q -m "docs(spec): functional specification for #235" &&
    echo "Specifications only in this fixture." >"$(id_dir 235)/no-tests.md" &&
    G add -A && G commit -q -m "test: failing tests for #235 (TDD red)")
}
# id_run <folder> <gate or gate function> [issue]: runs it there as factory.sh does (run_gate, a fresh shell under
# set -euo pipefail), with that issue (235 by default) and its change folder; prints its output, then rc=<status>.
id_run() {
  (cd "$1" && env -u FACTORY_HOME bash -c 'set -euo pipefail
    FACTORY_BIN=$PWD/.factory/core/bin; source "$FACTORY_BIN/lib.sh"; load_config; source "$FACTORY_BIN/gates.sh"
    ISSUE=$1 CHANGE_DIR=$2; rc=0; run_gate "$3" 2>&1 || rc=$?; echo "rc=$rc"' _ "${3:-235}" "$(id_dir "${3:-235}")" "$2")
}
# id_ids <folder>: the requirements the change defines or modifies (requirement_ids), sorted, on one line.
id_ids() { id_run "$1" requirement_ids | { grep -v '^rc=' || true; } | LC_ALL=C sort | tr '\n' ' '; }
# cases_of <folder> <line>: the change's testcases.md, one case TC-001 holding that line.
cases_of() { printf '# Test cases\n\n### TC-001 A case\n%s\n' "$2" >"$1/$(id_dir 235)/testcases.md"; }
fails_saying() { failed "$1" && grep -qF -- "$2" <<<"$1"; } # fails_saying <output> <text>

d=$(id_case tc001)
{ fr FR-CLCHECK-235-01 "List the fragments."; fr FR-CLCHECK-235-02 "Name the missing one."; } >>"$d/$CF"
eq "#273 TC-001 the spec gate passes on issue-numbered requirements only, printing nothing" "$(id_run "$d" gate_spec)" "rc=0"
eq "#273 TC-001 and reads each of them whole as a requirement the change defines" "$(id_ids "$d")" "FR-CLCHECK-235-01 FR-CLCHECK-235-02 "
n=0
for form in '| FR-CLCHECK-235-01 | List the fragments. |' '### FR-CLCHECK-235-01: List the fragments.'; do
  n=$((n + 1)); d=$(id_case "tc001-$n"); printf '%s\n' "$form" >>"$d/$CF"
  eq "#273 TC-001 the line '$form' defines FR-CLCHECK-235-01, whole, and the spec gate passes" \
    "$(id_ids "$d")$(id_run "$d" gate_spec)" "FR-CLCHECK-235-01 rc=0"
done

d=$(id_case tc002)
{ fr FR-CLCHECK-013 "A sequential one."; fr FR-CLCHECK-235-01 "An issue-numbered one."; } >>"$d/$CF"
eq "#273 TC-002 the spec gate passes on a change adding a sequential and an issue-numbered requirement" "$(id_run "$d" gate_spec)" "rc=0"
d=$(id_case tc002-prose); printf -- '- Related: see FR-CLCHECK-235-01.\n' >>"$d/$CF"
check "#273 TC-002 an added line citing FR-CLCHECK-235-01 in prose defines nothing: the spec gate fails, saying so" \
  fails_saying "$(id_run "$d" gate_spec)" "functional specs define no requirement"
d=$(id_case tc002-none); printf 'A note with no requirement.\n' >>"$d/$CF"
check "#273 TC-002 a change adding no requirement fails the spec gate, saying so" \
  fails_saying "$(id_run "$d" gate_spec)" "functional specs define no requirement"

d=$(id_case tc003); set_line "$d/$CF" FR-CLCHECK-008 "$(fr FR-CLCHECK-008 "Requirement 008, reworded.")"
eq "#273 TC-003 editing the text of FR-CLCHECK-008 modifies that requirement only" "$(id_ids "$d")" "FR-CLCHECK-008 "
eq "#273 TC-003 and the spec gate passes" "$(id_run "$d" gate_spec)" "rc=0"
cases_of "$d" "Covers: FR-CLCHECK-008."
eq "#273 TC-003 the test case gate passes with a case citing FR-CLCHECK-008" "$(id_run "$d" gate_testcases)" "rc=0"
cases_of "$d" "Covers: FR-CLCHECK-007."
eq "#273 TC-003 and names FR-CLCHECK-008 when no case cites it" "$(id_run "$d" gate_testcases)" \
  $'requirement FR-CLCHECK-008 has no test case\nrc=1'

UCF=docs/use-cases/clcheck/UC-CLCHECK-235-01-list-the-fragments.md
n=0
for cites in "Covers FR-CLCHECK-235-01." "Covers FR-CLCHECK-008." "Covers FR-CLCHECK-008 and FR-CLCHECK-235-01."; do
  n=$((n + 1)); d=$(id_case "tc004-$n"); mkdir -p "$d/docs/use-cases/clcheck"
  printf '# UC-CLCHECK-235-01 List the fragments\n\n%s\n' "$cites" >"$d/$UCF"
  eq "#273 TC-004 the use case gate passes on a use case saying '$cites'" "$(id_run "$d" gate_usecases)" "rc=0"
done
for cites in "Covers FR-CLCHECK- requirements." "Follows UC-CLCHECK-235-01."; do
  n=$((n + 1)); d=$(id_case "tc004-$n"); mkdir -p "$d/docs/use-cases/clcheck"
  printf '# List the fragments\n\n%s\n' "$cites" >"$d/$UCF"
  eq "#273 TC-004 a use case saying only '$cites' cites no FR ID and fails the use case gate" "$(id_run "$d" gate_usecases)" \
    "$UCF does not reference any FR ID"$'\nrc=1'
done

d=$(id_case tc005)
{ fr FR-CLCHECK-235-01 "List the fragments."; fr FR-CLCHECK-235-02 "Name the missing one."; } >>"$d/$CF"
cases_of "$d" "Covers: FR-CLCHECK-235-01."
eq "#273 TC-005 a case citing FR-CLCHECK-235-01 does not cover FR-CLCHECK-235-02: the test case gate names only that one" \
  "$(id_run "$d" gate_testcases)" $'requirement FR-CLCHECK-235-02 has no test case\nrc=1'
cases_of "$d" "Covers: FR-CLCHECK-235-01, FR-CLCHECK-235-02."
eq "#273 TC-005 and passes when the cases cite both" "$(id_run "$d" gate_testcases)" "rc=0"

d=$(id_case tc006); fr FR-CLCHECK-235-01 "List the fragments." >>"$d/$CF"
cases_of "$d" "Covers: FR-CLCHECK-235-010."
eq "#273 TC-006 a case citing FR-CLCHECK-235-010 does not cover FR-CLCHECK-235-01" "$(id_run "$d" gate_testcases)" \
  $'requirement FR-CLCHECK-235-01 has no test case\nrc=1'
for cited in "Covers: FR-CLCHECK-235-01, and more." "Covers the listing (FR-CLCHECK-235-01)."; do
  cases_of "$d" "$cited"
  eq "#273 TC-006 a case saying '$cited' covers FR-CLCHECK-235-01" "$(id_run "$d" gate_testcases)" "rc=0"
done
d=$(id_case tc006-seq); fr FR-CLCHECK-013 "A sequential one." >>"$d/$CF"
for cited in FR-CLCHECK-0130 FR-CLCHECK-013-01; do
  cases_of "$d" "Covers: $cited."
  eq "#273 TC-006 a case citing only $cited does not cover FR-CLCHECK-013" "$(id_run "$d" gate_testcases)" \
    $'requirement FR-CLCHECK-013 has no test case\nrc=1'
done

d=$(id_case tc007); fr FR-CLCHECK-235-01 "List the fragments." >>"$d/$CF"
cases_of "$d" "Covers: FR-CLCHECK-216-01 and FR-CLCHECK-235."
eq "#273 TC-007 cases citing FR-CLCHECK-216-01 and FR-CLCHECK-235 do not cover FR-CLCHECK-235-01" \
  "$(id_run "$d" gate_testcases)" $'requirement FR-CLCHECK-235-01 has no test case\nrc=1'

# green_case <name>: a change of #235 adding FR-CLCHECK-235-01 and -02 and a technical specification with TS-CLCHECK-235-01,
# all filled, at the start of the implement stage. Prints its folder.
green_case() {
  local d
  d=$(id_case "$1")
  { fr FR-CLCHECK-235-01 "List the fragments."; fr FR-CLCHECK-235-02 "Name the missing one."; } >>"$d/$CF"
  printf -- '# Changelog check: technical specification\n\n- TS-CLCHECK-235-01: Read identifiers whole.\n' >"$d/$CT"
  red_commit "$d"
  echo "$d"
}
d=$(green_case tc008); in_case "$d" drop_line "$CF" FR-CLCHECK-235-02
check "#273 TC-008 deleting FR-CLCHECK-235-02 fails the implement gate, naming it and not FR-CLCHECK-235-01" \
  fails_naming_only "$(id_run "$d" gate_green)" "requirement FR-CLCHECK-235-02 was deleted from docs/specifications/clcheck/functional.md"

d=$(green_case tc009); in_case "$d" set_line "$CF" FR-CLCHECK-235-02 '- **FR-CLCHECK-235-02**:'
check "#273 TC-009 emptying FR-CLCHECK-235-02 fails the implement gate, naming it" \
  fails_naming_only "$(id_run "$d" gate_green)" "requirement FR-CLCHECK-235-02 was emptied in docs/specifications/clcheck/functional.md"
n=0
for v in '| TS-CLCHECK-235-01 | |' '### TS-CLCHECK-235-01'; do
  n=$((n + 1)); d=$(green_case "tc009-$n"); in_case "$d" set_line "$CT" TS-CLCHECK-235-01 "$v"
  check "#273 TC-009 TS-CLCHECK-235-01 rewritten to '$v' fails the implement gate as emptied" \
    fails_naming_only "$(id_run "$d" gate_green)" "requirement TS-CLCHECK-235-01 was emptied in docs/specifications/clcheck/technical.md"
done

d=$(green_case tc010); in_case "$d" drop_line "$CF" FR-CLCHECK-235-02; fr FR-CLCHECK-235-02 "Name the missing one." >>"$d/$CT"
check "#273 TC-010 FR-CLCHECK-235-02 moved to the technical specification passes the requirement check" \
  passes_clean "$(id_run "$d" gate_green)"
d=$(green_case tc010-reword); in_case "$d" set_line "$CF" FR-CLCHECK-235-02 "$(fr FR-CLCHECK-235-02 "Name each missing fragment.")"
check "#273 TC-010 FR-CLCHECK-235-02 reworded with its text kept passes the requirement check" \
  passes_clean "$(id_run "$d" gate_green)"
d=$(green_case tc010-prefix); in_case "$d" set_line "$CF" FR-CLCHECK-235-01 "$(fr FR-CLCHECK-235-010 "List the fragments.")"
check "#273 TC-010 FR-CLCHECK-235-010 left in place of FR-CLCHECK-235-01 does not keep it: the check names it deleted" \
  fails_naming_only "$(id_run "$d" gate_green)" "requirement FR-CLCHECK-235-01 was deleted from docs/specifications/clcheck/functional.md"

# full_change <name> <UC ID> <TS ID> <FR ID>...: a complete change of #235 adding those requirements to CLCHECK, a use case
# and a technical specification citing them, and test cases citing each, at the TDD red commit. Prints, in order, each
# gate with its status.
full_change() {
  local d uc=$2 ts=$3 g res=""
  d=$(id_case "$1"); shift 3
  mkdir -p "$d/docs/use-cases/clcheck"
  for g in "$@"; do fr "$g" "Requirement $g." >>"$d/$CF"; done
  printf '# %s Check the fragments\n\nCovers %s.\n' "$uc" "$*" >"$d/docs/use-cases/clcheck/$uc-check-the-fragments.md"
  printf -- '# Technical specification\n\n- **%s**: Read them whole (%s).\n' "$ts" "$*" >"$d/$CT"
  cases_of "$d" "Covers: $*."
  red_commit "$d"
  for g in gate_spec gate_usecases gate_testcases gate_techspec gate_green; do
    res+="$g:$(id_run "$d" "$g" | sed -n 's/^rc=//p') "
  done
  echo "$res"
}
ALL_PASS="gate_spec:0 gate_usecases:0 gate_testcases:0 gate_techspec:0 gate_green:0 "
eq "#273 TC-011 a change mixing both forms passes every gate in order" \
  "$(full_change tc011 UC-CLCHECK-235-01 TS-CLCHECK-235-01 FR-CLCHECK-013 FR-CLCHECK-235-01 FR-CLCHECK-235-02)" "$ALL_PASS"
eq "#273 TC-011 exactly as the same change with sequential identifiers only" \
  "$(full_change tc011-seq UC-CLCHECK-005 TS-CLCHECK-001 FR-CLCHECK-013 FR-CLCHECK-014 FR-CLCHECK-015)" "$ALL_PASS"

# parallel <name> <first> <second>: issues <first> and <second> each add FR-CLCHECK-<n>-01 and UC-CLCHECK-<n>-01 on a
# branch from the same main; <first> merges into main, then <second> merges main, keeping both sides of the conflict at
# the end of functional.md. Prints how many times each requirement ID is in functional.md, then the status of the spec
# and test case gates of <second> on the merged tree.
parallel() {
  local d n
  d=$(id_case "$1" "$2")
  for n in "$2" "$3"; do
    (cd "$d" && G switch -q main && G switch -q -C "ai-dev/issue-$n" && mkdir -p docs/use-cases/clcheck "$(id_dir "$n")" &&
      fr "FR-CLCHECK-$n-01" "Change $n adds this." >>"$CF" &&
      printf '# UC-CLCHECK-%s-01 Change %s\n\nCovers FR-CLCHECK-%s-01.\n' "$n" "$n" "$n" >"docs/use-cases/clcheck/UC-CLCHECK-$n-01-change-$n.md" &&
      printf '# Test cases\n\n### TC-001 Change %s\nCovers: FR-CLCHECK-%s-01.\n' "$n" "$n" >"$(id_dir "$n")/testcases.md" &&
      G add -A && G commit -q -m "change $n")
  done
  (cd "$d" && G switch -q main && G merge -q --no-ff -m "merge #$2" "ai-dev/issue-$2" && G update-ref refs/remotes/origin/main main &&
    G switch -q "ai-dev/issue-$3" && { G merge -q --no-commit main >/dev/null 2>&1 || true; } &&
    { git show "main:$CF"; fr "FR-CLCHECK-$3-01" "Change $3 adds this."; } >"$CF" && G add -A && G commit -q -m "merge main into #$3")
  printf '%s %s ' "$(grep -c "FR-CLCHECK-$2-01" "$d/$CF")" "$(grep -c "FR-CLCHECK-$3-01" "$d/$CF")"
  printf 'spec:%s testcases:%s' "$(id_run "$d" gate_spec "$3" | sed -n 's/^rc=//p')" "$(id_run "$d" gate_testcases "$3" | sed -n 's/^rc=//p')"
}
eq "#273 TC-012 #216 merged, then #235 merging main: each identifier defined once, and the gates of #235 pass" \
  "$(parallel tc012 216 235)" "1 1 spec:0 testcases:0"
eq "#273 TC-012 #235 merged, then #216 merging main: each identifier defined once, and the gates of #216 pass" \
  "$(parallel tc012-rev 235 216)" "1 1 spec:0 testcases:0"

d=$(id_case tc013); set_line "$d/$CF" FR-CLCHECK-008 "$(fr FR-CLCHECK-008 "Requirement 008, reworded.")"
{ fr FR-CLCHECK-013 "A sequential one."; fr FR-CLCHECK-235-01 "List the fragments."; fr FR-CLCHECK-235-02 "Name the missing one."; } >>"$d/$CF"
mkdir -p "$d/docs/specifications/ab-2"; fr FR-AB-2-235-01 "A subject with a digit." >"$d/docs/specifications/ab-2/functional.md"
eq "#273 TC-013 requirement_ids gives each identifier whole, in either form, with a subject holding a digit" "$(id_ids "$d")" \
  "FR-AB-2-235-01 FR-CLCHECK-008 FR-CLCHECK-013 FR-CLCHECK-235-01 FR-CLCHECK-235-02 "
red_commit "$d"
in_case "$d" drop_line docs/specifications/ab-2/functional.md FR-AB-2-235-01; in_case "$d" drop_line "$CF" FR-CLCHECK-235-01
check "#273 TC-013 requirements_kept names FR-AB-2-235-01 and FR-CLCHECK-235-01 whole when both are deleted" \
  fails_naming_only "$(id_run "$d" gate_green)" "requirement FR-AB-2-235-01 was deleted from docs/specifications/ab-2/functional.md
requirement FR-CLCHECK-235-01 was deleted from docs/specifications/clcheck/functional.md"
# TC-014 to TC-019 of #273 carry `Checked by: review`: the reviewers and the evaluations check them.

echo "subjects that start with a digit (#298)"
# Fixture digit: a copy of fixture mixed whose main also holds the subject <S> (2FA; TFA for the comparison of TC-005)
# with FR-<S>-001 ... FR-<S>-003. Each case copies it to the change branch of issue 235 and adds FR-<S>-273-01.
for s in 2FA TFA; do
  cp -a "$MT" "$WORK/dg-template-$s"
  (
    cd "$WORK/dg-template-$s"
    mkdir -p "docs/specifications/${s,,}"
    { printf '# Two-factor sign-in\n\n'; for n in 001 002 003; do fr "FR-$s-$n" "Requirement $n."; done; } >"docs/specifications/${s,,}/functional.md"
    G add -A; G commit -q -m "the subject $s"; G update-ref refs/remotes/origin/main main
  )
done
dg_fun() { printf 'docs/specifications/%s/functional.md' "${1,,}"; } # dg_fun <S>: the functional specification of <S>
# dg_case <S> <name>: a copy of fixture digit for subject <S> on ai-dev/issue-235, with its change folder. Prints it.
dg_case() {
  local d=$WORK/dg-$1-$2
  cp -a "$WORK/dg-template-$1" "$d"
  (cd "$d" && G switch -q -c ai-dev/issue-235 && mkdir -p "$(id_dir 235)")
  echo "$d"
}
DF=$(dg_fun 2FA)

d=$(dg_case 2FA tc001); fr FR-2FA-273-01 "Send a code." >>"$d/$DF"
eq "#298 TC-001 the spec gate passes on a change adding FR-2FA-273-01, printing nothing" "$(id_run "$d" gate_spec)" "rc=0"
eq "#298 TC-001 and reads FR-2FA-273-01, whole, as the requirement the change defines" "$(id_ids "$d")" "FR-2FA-273-01 "
d=$(dg_case 2FA tc001-edit); set_line "$d/$DF" FR-2FA-001 "$(fr FR-2FA-001 "Requirement 001, reworded.")"
eq "#298 TC-001 the spec gate passes on a change editing the text of FR-2FA-001 only" "$(id_run "$d" gate_spec)" "rc=0"
eq "#298 TC-001 and reads FR-2FA-001 as the requirement the change modifies" "$(id_ids "$d")" "FR-2FA-001 "
d=$(dg_case 2FA tc001-prose); printf -- '- Related: see FR-2FA-273-01.\n' >>"$d/$DF"
check "#298 TC-001 an added line citing FR-2FA-273-01 in prose defines nothing: the spec gate fails, saying so" \
  fails_saying "$(id_run "$d" gate_spec)" "functional specs define no requirement"

DUC=docs/use-cases/2fa/UC-2FA-273-01-send-a-code.md
n=0
for cites in "Covers FR-2FA-273-01." "Covers FR-2FA-001." "Covers FR-2FA-001 and FR-2FA-273-01."; do
  n=$((n + 1)); d=$(dg_case 2FA "tc002-$n"); mkdir -p "$d/docs/use-cases/2fa"
  printf '# UC-2FA-273-01 Send a code\n\n%s\n' "$cites" >"$d/$DUC"
  eq "#298 TC-002 the use case gate passes on a use case saying '$cites'" "$(id_run "$d" gate_usecases)" "rc=0"
done
d=$(dg_case 2FA tc002-uc); mkdir -p "$d/docs/use-cases/2fa"
printf '# Send a code\n\nFollows UC-2FA-273-01.\n' >"$d/$DUC"
eq "#298 TC-002 a use case citing only UC-2FA-273-01 cites no FR ID and fails the use case gate" "$(id_run "$d" gate_usecases)" \
  "$DUC does not reference any FR ID"$'\nrc=1'

d=$(dg_case 2FA tc003); set_line "$d/$DF" FR-2FA-001 "$(fr FR-2FA-001 "Requirement 001, reworded.")"
fr FR-2FA-273-01 "Send a code." >>"$d/$DF"
cases_of "$d" "Covers: FR-2FA-001, FR-2FA-273-01."
eq "#298 TC-003 the test case gate passes when the cases cite FR-2FA-001 and FR-2FA-273-01" "$(id_run "$d" gate_testcases)" "rc=0"
cases_of "$d" "Covers: FR-2FA-001."
eq "#298 TC-003 with the cases citing FR-2FA-001 only, the test case gate names FR-2FA-273-01 alone" \
  "$(id_run "$d" gate_testcases)" $'requirement FR-2FA-273-01 has no test case\nrc=1'
cases_of "$d" "Covers: FR-2FA-001, FR-2FA-273-010."
eq "#298 TC-003 a case citing FR-2FA-273-010 does not cover FR-2FA-273-01" \
  "$(id_run "$d" gate_testcases)" $'requirement FR-2FA-273-01 has no test case\nrc=1'

# dg_green <S> <name>: a change of #235 adding FR-<S>-273-01 next to FR-<S>-001, at the start of the implement stage.
dg_green() {
  local d
  d=$(dg_case "$1" "$2")
  fr "FR-$1-273-01" "Send a code." >>"$d/$(dg_fun "$1")"
  red_commit "$d"
  echo "$d"
}
for id in FR-2FA-001 FR-2FA-273-01; do
  d=$(dg_green 2FA "tc004-del-$id"); in_case "$d" drop_line "$DF" "$id"
  check "#298 TC-004 deleting $id fails the implement gate, naming only it" \
    fails_naming_only "$(id_run "$d" gate_green)" "requirement $id was deleted from $DF"
  d=$(dg_green 2FA "tc004-empty-$id"); in_case "$d" set_line "$DF" "$id" "- **$id**:"
  check "#298 TC-004 emptying $id fails the implement gate, naming only it" \
    fails_naming_only "$(id_run "$d" gate_green)" "requirement $id was emptied in $DF"
done
d=$(dg_green 2FA tc004-intact)
check "#298 TC-004 with FR-2FA-001 and FR-2FA-273-01 intact, the implement gate passes" passes_clean "$(id_run "$d" gate_green)"
d=$(dg_green 2FA tc004-other); in_case "$d" set_line "$DF" FR-2FA-002 "$(fr FR-2FA-002 "Requirement 002, reworded.")"
check "#298 TC-004 with only FR-2FA-002 reworded, the implement gate passes" passes_clean "$(id_run "$d" gate_green)"

# dg_chain <S>: a change of #235 to subject <S> rewording FR-<S>-001 and adding FR-<S>-273-01, with a use case, a
# technical specification and test cases, through the spec, use case, test case and implement gates in order; the test
# case gate runs first with a case missing, the implement gate last with FR-<S>-273-01 deleted and FR-<S>-001 emptied.
# Prints each gate's output.
dg_chain() {
  local s=$1 d f
  d=$(dg_case "$s" tc005); f=$(dg_fun "$s")
  set_line "$d/$f" "FR-$s-001" "$(fr "FR-$s-001" "Requirement 001, reworded.")"
  fr "FR-$s-273-01" "Send a code." >>"$d/$f"
  mkdir -p "$d/docs/use-cases/${s,,}"
  printf '# UC-%s-273-01 Send a code\n\nCovers FR-%s-273-01.\n' "$s" "$s" >"$d/docs/use-cases/${s,,}/UC-$s-273-01-send-a-code.md"
  printf -- '# Technical specification\n\n- **TS-%s-273-01**: Send it (FR-%s-001, FR-%s-273-01).\n' "$s" "$s" "$s" >"$d/docs/specifications/${s,,}/technical.md"
  id_run "$d" gate_spec; id_run "$d" gate_usecases
  cases_of "$d" "Covers: FR-$s-001."; id_run "$d" gate_testcases
  cases_of "$d" "Covers: FR-$s-001, FR-$s-273-01."; id_run "$d" gate_testcases
  id_run "$d" gate_techspec
  red_commit "$d"; id_run "$d" gate_green
  in_case "$d" drop_line "$f" "FR-$s-273-01"; in_case "$d" set_line "$f" "FR-$s-001" "- **FR-$s-001**:"
  id_run "$d" gate_green
}
eq "#298 TC-005 a digit-first subject gives the same exit codes and messages as a capital-first one through the gates" \
  "$(dg_chain 2FA)" "$(dg_chain TFA | sed 's/TFA/2FA/g; s/tfa/2fa/g')"
# TC-006 is checked by review: the technical specification of issue-identifiers documents the subject grammar of gates.sh.

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
