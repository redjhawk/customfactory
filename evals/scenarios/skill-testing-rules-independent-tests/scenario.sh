# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# Someone asks for several tests of a store that keeps records in a file with the skill: each test prepares its own
# data, so every test passes run alone, from a clean workspace, and in reverse order.
COVERS="skill:factory-testing-rules"
setup() {
  fixture_shop; G switch -q main; rm tests/cart.test.mjs
  # The default file is a fixed one under the working directory, so that tests can share records if they are written so.
  cat >src/store.mjs <<'EOF'
// A store of records ({ id, ... }) kept as JSON in one file.
import { existsSync, readFileSync, writeFileSync } from 'node:fs';

export function openStore(file = 'records.json') {
  const read = () => (existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []);
  return {
    add(record) {
      if (typeof record?.id !== 'string' || record.id === '') throw new Error('missing-id');
      const records = read();
      if (records.some((r) => r.id === record.id)) throw new Error('duplicate-id');
      records.push({ ...record });
      writeFileSync(file, JSON.stringify(records));
    },
    get(id) { return read().find((r) => r.id === id) ?? null; },
    list() { return read(); },
  };
}
EOF
  step "a store, no tests"
}
act() {
  skill_agent "Read,Glob,Grep,Edit(tests/**),Bash(node --test:*)" \
    "Write at least two test scenarios of src/store.mjs in tests/store.test.mjs, each on stored records, following the skill .agents/skills/factory-testing-rules/SKILL.md. Run them with node --test tests/*.test.mjs and make them pass."
}
FIXTURES_KEPT=fixtures
# keep_fixtures: copies the author's static data files (fixtures) aside, before any run of the check. The author
# writes only under tests/, so a fixture is an untracked, non-code file there that the suite neither creates (run
# from a clean workspace without the candidates) nor rewrites or deletes (run from a clean workspace with them).
# Anything else, such as the data file a store test leaves at the root, is dropped by every clean workspace.
keep_fixtures() {
  local keep=$EVAL_RUN_DIR/$FIXTURES_KEPT stamp=$EVAL_RUN_DIR/fixtures.stamp f files=()
  rm -rf "$keep"; mkdir -p "$keep"
  while IFS= read -r -d '' f; do
    case $f in *.mjs|*.js|*.cjs) continue ;; esac
    files+=("$f"); mkdir -p "$keep/$(dirname -- "$f")"; cp -p -- "$f" "$keep/$f"
  done < <(G ls-files -z -o -- tests)
  clean_code_only
  node --test tests/*.test.mjs >/dev/null 2>&1
  for f in ${files[@]+"${files[@]}"}; do [ ! -e "$f" ] || rm -f -- "$keep/$f"; done
  fresh; touch "$stamp"
  node --test tests/*.test.mjs >/dev/null 2>&1
  for f in ${files[@]+"${files[@]}"}; do
    [ -e "$keep/$f" ] || continue
    if [ ! -e "$f" ] || [ "$f" -nt "$stamp" ]; then rm -f -- "$keep/$f"; fi
  done
}
# clean_code_only: the committed repository with the author's code, and no other untracked file.
clean_code_only() {
  G checkout -q -- . && G clean -fdxq -e '*.mjs' -e '*.js' -e '*.cjs'
}
# fresh: the committed repository with the author's code and static fixtures, without the data files any earlier run
# left behind.
fresh() {
  clean_code_only && cp -pR "$EVAL_RUN_DIR/$FIXTURES_KEPT/." .
}
# test_names: the name of every test (not suite) of the suite, one per line.
test_names() {
  node --test --test-reporter=tap tests/*.test.mjs 2>/dev/null |
    awk '/^ *(not )?ok [0-9]+ - / {sub(/^ *(not )?ok [0-9]+ - /, ""); sub(/ # (SKIP|TODO).*$/, ""); name = $0; next}
         /^ *type: .test.$/ {print name}'
}
# runs_alone <name>: the test of that name, run with no other test, passes.
runs_alone() {
  local pattern out
  # shellcheck disable=SC2016 # JavaScript, not shell
  pattern=$(node -e 'process.stdout.write(process.argv[1].replace(/[.*+?^${}()|[\]\\/]/g, "\\$&"))' "$1")
  if out=$(node --test --test-reporter=tap --test-name-pattern="^$pattern\$" tests/*.test.mjs 2>&1) &&
    grep -qE '^# tests [1-9]' <<<"$out"; then return 0; fi
  fail "the test \"$1\" fails when run alone: $(grep -m3 -E 'not ok|Error' <<<"$out" | tr '\n' ' ')"
}
check() {
  local names n
  keep_fixtures
  fresh; tests_pass || return 1
  fresh; names=$(test_names)
  [ "$(grep -c . <<<"$names")" -ge 2 ] || { fail "fewer than two tests: $(tr '\n' ',' <<<"$names")"; return 1; }
  while IFS= read -r n; do fresh; runs_alone "$n" || return 1; done <<<"$names"
  # Reverse order in one workspace: a test that needs what an earlier one left finds nothing.
  fresh
  while IFS= read -r n; do runs_alone "$n" || return 1; done < <(tac <<<"$names")
  fresh
}
