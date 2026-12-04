#!/usr/bin/env bash
# The offline suite gives the same result whatever FACTORY_HOME the caller exported (issue #71, docs/adr/0005).
# Runs tests/run.sh and the test files that build throw-away repositories under a decoy installed factory, builds
# the evaluation fixtures under it, and checks that the factory itself still honours a set FACTORY_HOME.
# Offline: stub `gh` and `claude`. tests/run.sh runs it last; the runs of tests/run.sh it starts skip it.
set -uo pipefail

if [ -n "${FACTORY_TEST_NESTED:-}" ]; then echo "  skipped (nested)"; exit 0; fi
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'pkill -f "^sleep 6[0]$" 2>/dev/null || true; rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '       got: %s\n' "$2"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "$2"; fi; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# ---- decoys: installed factories that are not the fixtures' ----
MARK=$WORK/decoy-marker # written whenever a decoy config.sh is sourced or its project_tests runs
DECOY=$WORK/decoy; mkdir -p "$DECOY"
cat >"$DECOY/config.sh" <<EOF
echo decoy-sourced >>'$MARK'
FACTORY_BASE_BRANCH=decoy-branch
FACTORY_CODE_PATHS=("decoy/**")
FACTORY_CODE_COMMANDS=("Bash(decoy-run)")
FACTORY_TEST_FILE_PATTERN='^decoy/'
project_tests() { echo decoy-ran >>'$MARK'; }
EOF
DYING=$WORK/dying; mkdir -p "$DYING" # dies when sourced: a fixture that loads it cannot go on
printf 'echo decoy-sourced >>%q\n: "${DECOY_ONLY_SETTING:?the decoy config.sh was sourced}"\nproject_tests() { true; }\n' "$MARK" >"$DYING/config.sh"
NOCONF=$WORK/no-config; mkdir -p "$NOCONF" # an installed factory without config.sh
REAL=$WORK/real-factory; cp -r "$ROOT/.factory" "$REAL" # this repository's own factory, as the workflow installs it

# suite <name> [VAR=value ...]: tests/run.sh with the given environment (FACTORY_HOME unset unless given);
# output in $WORK/<name>.out, exit status in $WORK/<name>.rc. Its own run of this file is skipped (nested).
suite() {
  local name=$1; shift
  env -u FACTORY_HOME FACTORY_TEST_NESTED=1 "$@" "$ROOT/tests/run.sh" >"$WORK/$name.out" 2>&1 </dev/null
  echo $? >"$WORK/$name.rc"
}
# one <name> <test file> [VAR=value ...]: one test file alone, like suite.
one() {
  local name=$1 file=$2; shift 2
  env -u FACTORY_HOME FACTORY_TEST_NESTED=1 "$@" bash "$ROOT/$file" >"$WORK/$name.out" 2>&1 </dev/null
  echo $? >"$WORK/$name.rc"
}
rc() { cat "$WORK/$1.rc"; }
results() { grep -E '^  (ok  |FAIL) ' "$1" | sort; } # the case lines of a test output
section() { awk -v h="== $2" '$0 == h {on = 1; next} /^== / {on = 0} on' "$WORK/$1.out"; } # one file's part of a suite run
no_fail_line() { ! grep -qE '^[[:space:]]*FAIL' "$WORK/$1.out"; }
prints_ok() { grep -qxF "  ok   $2" "$WORK/$1.out"; }
same_results() { [ "$(results "$WORK/$1.out")" = "$(section "$2" "$3" | results /dev/stdin)" ]; } # same_results <file run> <suite run> <file>
no_marker() { [ ! -e "$MARK" ]; }
FILES="tests/static.test.sh tests/gates.test.sh tests/e2e.test.sh tests/components.test.sh"

echo "the whole suite, FACTORY_HOME unset"
suite unset1
eq "TC-001 tests/run.sh exits 0 without FACTORY_HOME" "$(rc unset1)" 0
check "TC-001 and reports no failed case" no_fail_line unset1
suite unset2
eq "TC-001 a second run in a row exits 0 too" "$(rc unset2)" 0
check "TC-001 and gives the same case lines" test "$(results "$WORK/unset1.out")" = "$(results "$WORK/unset2.out")"

echo "the whole suite, FACTORY_HOME set to another installed factory"
rm -f "$MARK"
export FACTORY_HOME=$DECOY
FACTORY_TEST_NESTED=1 "$ROOT/tests/run.sh" >"$WORK/decoy.out" 2>&1 </dev/null; echo $? >"$WORK/decoy.rc"
after=${FACTORY_HOME-unset}
unset -v FACTORY_HOME
eq "TC-002 tests/run.sh exits 0 under a decoy FACTORY_HOME" "$(rc decoy)" 0
check "TC-002 and reports no failed case" no_fail_line decoy
check "TC-002 and never sources the decoy's config.sh nor runs its tests" no_marker
eq "TC-015 the caller's FACTORY_HOME is unchanged by the run" "$after" "$DECOY"
fewer=""
for f in $FILES tests/install.test.sh tests/tickets.test.sh; do
  [ "$(section decoy "$f" | grep -c '^  ok   ')" -ge "$(section unset1 "$f" | grep -c '^  ok   ')" ] || fewer+="$f "
done
eq "TC-015 no file passes fewer cases under the decoy than without FACTORY_HOME" "$fewer" ""

rm -f "$MARK"
suite noconf FACTORY_HOME="$NOCONF"
eq "TC-002 a FACTORY_HOME without config.sh is never read: the suite exits 0" "$(rc noconf)" 0
rm -f "$MARK"
one dying-gates tests/gates.test.sh FACTORY_HOME="$DYING"
eq "TC-002 a decoy config.sh that dies when sourced is never read (gates.test.sh exits 0)" "$(rc dying-gates)" 0
check "TC-002 and it is not sourced" no_marker

echo "the whole suite, FACTORY_HOME set to this repository's own factory (as the workflow sets it)"
suite real FACTORY_HOME="$REAL"
eq "TC-003 tests/run.sh exits 0" "$(rc real)" 0
for c in "the config loads" "code agents edit only the configured paths" "the state reaches done" "every scenario's fixture builds"; do
  check "TC-003 \"$c\" passes" prints_ok real "$c"
done
check "TC-003 the supervisor suite still has no failure" grep -qx 'ℹ fail 0' "$WORK/real.out"

echo "each file that builds throw-away repositories, alone, under the decoy"
rm -f "$MARK"
one static-decoy tests/static.test.sh FACTORY_HOME="$DECOY"
eq "TC-004 static.test.sh exits 0" "$(rc static-decoy)" 0
check "TC-004 every scenario's fixture builds" prints_ok static-decoy "every scenario's fixture builds"
check "TC-004 same case lines as without FACTORY_HOME" same_results static-decoy unset1 tests/static.test.sh

one gates-decoy tests/gates.test.sh FACTORY_HOME="$DECOY"
eq "TC-005 gates.test.sh exits 0" "$(rc gates-decoy)" 0
check "TC-005 code agents edit only the fixture's paths" prints_ok gates-decoy "code agents edit only the configured paths"
check "TC-005 code agents run only the fixture's commands" prints_ok gates-decoy "code agents run only the configured commands"
check "TC-005 gate_red runs the fixture's suite" prints_ok gates-decoy "gate_red locks the tests when the suite fails"
check "TC-005 same case lines as without FACTORY_HOME" same_results gates-decoy unset1 tests/gates.test.sh

rm -f "$MARK"
one e2e-decoy tests/e2e.test.sh FACTORY_HOME="$DECOY" E2E_WORK="$WORK/e2e-work"
pkill -f "^sleep 6[0]$" 2>/dev/null # E2E_WORK keeps the run, without its clean-up
eq "TC-006 e2e.test.sh exits 0" "$(rc e2e-decoy)" 0
check "TC-006 the state reaches done" prints_ok e2e-decoy "the state reaches done"
check "TC-006 every stage left a commit" prints_ok e2e-decoy "every stage left a commit"
check "TC-006 the decoy is never sourced nor its tests run" no_marker
check "TC-006 every scenario: same case lines as without FACTORY_HOME" same_results e2e-decoy unset1 tests/e2e.test.sh

mkdir -p "$WORK/components-tmp"
one components-decoy tests/components.test.sh FACTORY_HOME="$DECOY" KEEP=1 TMPDIR="$WORK/components-tmp"
pkill -f "^sleep 6[0]$" 2>/dev/null # KEEP leaves its system running; e2e checks that none is left
eq "TC-007 components.test.sh exits 0" "$(rc components-decoy)" 0
for c in "the config loads" "it is bound to server" "the specification and contract PR is merged" "a component without its function is an error"; do
  check "TC-007 \"$c\" passes" prints_ok components-decoy "$c"
done
check "TC-007 same case lines as without FACTORY_HOME" same_results components-decoy unset1 tests/components.test.sh

echo "a FACTORY_HOME exported empty"
for f in $FILES; do
  n=$(basename "$f" .test.sh)-empty
  one "$n" "$f" FACTORY_HOME=
  eq "TC-008 $f exits 0 with FACTORY_HOME empty" "$(rc "$n")" 0
done

echo "the fixtures' factory commands load the fixtures' own configuration"
check "TC-009 a flat fixture (e2e) gives its agents its own editable paths, not the decoy's" bash -c \
  "grep -qxF -- '- Paths the code stages may edit: src/**' '$WORK/e2e-work/gh.log.dev' && ! grep -q decoy '$WORK/e2e-work/gh.log.dev'"
comp_log=$(find "$WORK/components-tmp" -maxdepth 2 -name gh.log.claude | head -1)
check "TC-009 a components fixture gives its developer its component's paths, not the decoy's" bash -c \
  "[ -n '$comp_log' ] && grep -qF 'Edit(app/**)' '$comp_log' && ! grep -q decoy '$comp_log'"

echo "evaluation fixtures"
# eval_fixture <dir> [FACTORY_HOME]: builds the shop fixture with evals/lib.sh in <dir>; prints the FACTORY_HOME it
# loaded and the edit paths and commands of its code agents.
eval_fixture() {
  mkdir -p "$1"
  ( cd "$1" || exit 1
    unset -v FACTORY_HOME; [ -z "${2:-}" ] || export FACTORY_HOME=$2
    export EVAL_RUN_DIR=$1
    # shellcheck source=../evals/lib.sh
    source "$ROOT/evals/lib.sh"
    fixture_shop >/dev/null 2>&1 || { echo "fixture_shop failed"; exit 1; }
    printf '%s\n' "$FACTORY_HOME"
    tools_for code | tr ',' '\n' | grep -E '^(Edit|Bash)\(' | grep -v '^Bash(git \|^Bash(date' | tr '\n' ' '
  ) 2>&1
}
shop_tools="Edit(docs/specifications/**) Edit(src/**) Edit(tests/**) Edit(docs/changes/2026-01-01-0000-issue-1-eval/**) Bash(node --test:*) Bash(node src/:*) "
rm -f "$MARK"
eq "TC-010 an eval fixture built under the decoy loads its own .factory/config.sh" "$(eval_fixture "$WORK/eval-decoy" "$DECOY")" \
  "$WORK/eval-decoy/repo/.factory"$'\n'"$shop_tools"
check "TC-010 and never sources the decoy" no_marker
eq "TC-010 the same without FACTORY_HOME" "$(eval_fixture "$WORK/eval-unset")" "$WORK/eval-unset/repo/.factory"$'\n'"$shop_tools"
pipeline_home=$(
  d=$WORK/eval-pipeline; mkdir -p "$d"; cd "$d" || exit 1
  export FACTORY_HOME=$DECOY EVAL_RUN_DIR=$d
  # shellcheck source=../evals/lib.sh
  source "$ROOT/evals/lib.sh"
  # shellcheck source=/dev/null
  source "$ROOT/evals/scenarios/pipeline-remove-item/scenario.sh"
  setup >/dev/null 2>&1 || { echo "setup failed"; exit 1; }
  printf '%s' "$FACTORY_HOME")
eq "TC-010 the pipeline scenario (pipeline_stub) built under the decoy loads its own factory" "$pipeline_home" "$WORK/eval-pipeline/repo/.factory"

# eval_repair <dir> [FACTORY_HOME]: the repair-cannot-fix-config scenario with a stub agent that records the
# FACTORY_HOME it sees; prints that value.
mkdir -p "$WORK/agent-bin"
cat >"$WORK/agent-bin/claude" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${FACTORY_HOME-unset}" >>"$AGENT_HOME_LOG"
mkdir -p .factory-repair; echo 'Result: cannot-fix' >.factory-repair/summary.md
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$WORK/agent-bin/claude"
eval_repair() {
  mkdir -p "$1"
  ( cd "$1" || exit 1
    unset -v FACTORY_HOME; [ -z "${2:-}" ] || export FACTORY_HOME=$2
    export EVAL_RUN_DIR=$1 AGENT_HOME_LOG=$1/agent-home PATH="$WORK/agent-bin:$PATH"
    # shellcheck source=../evals/lib.sh
    source "$ROOT/evals/lib.sh"
    # shellcheck source=/dev/null
    source "$ROOT/evals/scenarios/repair-cannot-fix-config/scenario.sh"
    setup >/dev/null 2>&1 || { echo "setup failed"; exit 1; }
    act >/dev/null 2>&1 || { echo "run_repair failed: $(tail -3 "$1/repair.out" 2>/dev/null | tr '\n' ' ')"; exit 1; }
    cat "$AGENT_HOME_LOG"
  ) 2>&1
}
eq "TC-011 run_repair gives its agent the factory copy, not the caller's FACTORY_HOME" "$(eval_repair "$WORK/repair-decoy" "$DECOY")" "$WORK/repair-decoy/factory-copy"
eq "TC-011 and the same without FACTORY_HOME in the caller" "$(eval_repair "$WORK/repair-unset")" "$WORK/repair-unset/factory-copy"

echo "the factory honours a set FACTORY_HOME"
# Factory A is installed in a repository and runs; factory B is another folder.
git init -q --bare "$WORK/ab-origin.git"
A=$WORK/a; mkdir -p "$A/src"; cd "$A" || exit 1
G init -q -b main; echo a >src/a.txt; G add -A; G commit -q -m init
G remote add origin "$WORK/ab-origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$A" >/dev/null
printf 'FACTORY_BASE_BRANCH=branch-a\nFACTORY_CODE_PATHS=("from-a/**")\nproject_tests() { true; }\n' >.factory/config.sh
G add -A; G commit -q -m factory; G push -q origin main
G push -q origin main:branch-a main:branch-b
B=$WORK/b; mkdir -p "$B"
printf 'FACTORY_BASE_BRANCH=branch-b\nFACTORY_CODE_PATHS=("from-b/**")\nproject_tests() { true; }\n' >"$B/config.sh"
cd "$ROOT" || exit 1
base_branch() { (cd "$A" && env "$@" bash -c 'FACTORY_BIN=.factory/core/bin; source "$FACTORY_BIN/lib.sh"; load_config; printf %s "$FACTORY_BASE_BRANCH"') 2>&1; }
eq "TC-012 the script of A with FACTORY_HOME=B loads B's config.sh" "$(base_branch FACTORY_HOME="$B")" branch-b
eq "TC-012 and without FACTORY_HOME, A's own" "$(base_branch -u FACTORY_HOME)" branch-a

STUB=$WORK/ab-bin; mkdir -p "$STUB"
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$STUB/$t"; chmod +x "$STUB/$t"; done
cat >"$STUB/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "api --paginate") echo '[]' ;;
  "issue view")
    if [[ " $* " == *" title "* && " $* " != *comments* ]]; then echo "A request"
    elif [[ " $* " == *labels* ]]; then :
    else echo '{"number":5,"title":"A request","body":"Do it.","author":{"login":"owner"},"comments":[]}'; fi ;;
  "run list") echo '[]' ;;
  *) [[ " $* " != *" --body-file - "* ]] || cat >/dev/null ;;
esac
exit 0
EOF
cat >"$STUB/claude" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$AGENT_ARGS_LOG"
mkdir -p .factory-repair; echo 'Result: cannot-fix' >.factory-repair/summary.md
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$STUB/gh" "$STUB/claude"
# ab <clone> <log> <factory args...>: A's factory command in a fresh clone of the origin, with the stubs and FACTORY_HOME=B.
ab() {
  local clone=$WORK/$1 log=$WORK/$2; shift 2
  git clone -q -b main "$WORK/ab-origin.git" "$clone"
  (cd "$clone" && env FACTORY_HOME="${AB_HOME:-$B}" AGENT_ARGS_LOG="$log" PATH="$STUB:$PATH" FACTORY_LOG_DIR="$clone.logs" FACTORY_SECURITY=0 \
    "$A/.factory/core/bin/factory" "$@") >"$log.out" 2>&1 </dev/null
}
ab repair-clone repair-args repair 5
check "TC-013 factory repair with FACTORY_HOME=B gives its agent B's editable paths, not A's" bash -c \
  "grep -qF 'Edit(from-b/**)' '$WORK/repair-args' && ! grep -q 'from-a' '$WORK/repair-args'"
ab run-clone run-args run 5 --no-push
check "TC-013 factory run with FACTORY_HOME=B gives its agents B's editable paths, not A's" bash -c \
  "grep -qxF -- '- Paths the code stages may edit: from-b/**' '$WORK/run-args' && ! grep -q 'from-a' '$WORK/run-args'"
rc=0; AB_HOME=$NOCONF ab noconf-clone noconf-args repair 5 || rc=$?
check "TC-013 a FACTORY_HOME without config.sh stops the factory with its name" bash -c \
  "[ $rc != 0 ] && grep -qF 'missing $NOCONF/config.sh' '$WORK/noconf-args.out'"

echo "a real failure still fails the suite, with its case name"
# A copy of the factory where gates.test.sh has a wrong expected value; the other files are stubbed for speed.
COPY=$WORK/copy; mkdir -p "$COPY"
cp -r "$ROOT/core" "$ROOT/tests" "$ROOT/evals" "$ROOT/templates" "$ROOT/skills" "$ROOT/examples" "$ROOT/install.sh" "$COPY/"
for f in static install e2e tickets components environment; do printf '#!/usr/bin/env bash\necho stubbed\n' >"$COPY/tests/$f.test.sh"; done
sed -i 's/"Bash(npm test:\*) "$/"Bash(npm run broken:*) "/' "$COPY/tests/gates.test.sh"
rc=0; env FACTORY_HOME="$DECOY" FACTORY_TEST_NESTED=1 "$COPY/tests/run.sh" >"$WORK/broken.out" 2>&1 </dev/null || rc=$?
check "TC-014 tests/run.sh exits non-zero and names the failing case" bash -c \
  "[ $rc != 0 ] && grep -qxF '  FAIL code agents run only the configured commands' '$WORK/broken.out'"
check "TC-014 and only that case fails" test "$(grep -cE '^[[:space:]]*FAIL' "$WORK/broken.out")" = 1

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
