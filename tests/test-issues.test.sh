#!/usr/bin/env bash
# Every factory test runs on its own fake issue (#128, part of #127). The helper tests/fresh-issue.sh hands out a fresh
# issue (fresh_issue) that no other request of the suite run gets; the guard tests/hand-picked-issues.sh refuses a test
# file that writes a number as the issue of a factory run. The helper is sourced by throw-away scripts, the guard runs
# on throw-away folders; the offending lines are built at run time ("factory $R 70"), so this file holds none and the
# guard run on tests/ passes. Small copies of the repository run their tests/run.sh, never the whole suite: one with only
# a planted test file, one with only the test files this change edits. Offline: no GitHub, no Claude.
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
t() { local name=$1; shift; if "$@" >"$WORK/t.log" 2>&1; then ok "$name"; else ko "$name"; sed 's/^/       /' "$WORK/t.log" | head -20; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

HELPER=$ROOT/tests/fresh-issue.sh
GUARD=$ROOT/tests/hand-picked-issues.sh
PASS_LINE='ok   no test picks its fake issue by hand'
# The words of the offending lines, kept apart so that no line of this file is one.
R=run RF=run_factory ST=start FR=full_run FCR=factory_run RI=run_issue
# shellcheck source=tests/fresh-issue.sh
source "$HELPER"

# ---- the helper ----
# script <name> <body>: a throw-away script that sources the helper, then runs the body; prints its path
script() { local f=$WORK/scripts/$1; mkdir -p "$WORK/scripts"; printf '#!/usr/bin/env bash\nsource %q\n%s\n' "$HELPER" "$2" >"$f"; echo "$f"; }
issues_dir() { mktemp -d "$WORK/issues.XXXXXX"; }
# distinct <count> <text>: the text is exactly <count> lines, each a positive whole number, all different
distinct() {
  local n=$1 text=$2
  [ "$(grep -c . <<<"$text")" = "$n" ] && [ "$(grep -cxE '[1-9][0-9]*' <<<"$text")" = "$n" ] &&
    [ "$(sort -u <<<"$text" | grep -cxE '[1-9][0-9]*')" = "$n" ] || { echo "expected $n different positive numbers, got:"; printf '%s\n' "$text"; return 1; }
}
positive() { [[ $1 =~ ^[1-9][0-9]*$ ]] || { echo "not a positive whole number: '$1'"; return 1; }; }

echo "the helper"
ONE=$(script one.sh 'n=$(fresh_issue); echo "$n"; fresh_issue')
out=$(FACTORY_TEST_ISSUES=$(issues_dir) bash "$ONE" 2>/dev/null)
t "TC-001 a fresh issue taken into a variable with \$( ) is a positive whole number" positive "$(sed -n 1p <<<"$out")"
t "TC-001 a fresh issue printed by fresh_issue itself is a positive whole number" positive "$(sed -n 2p <<<"$out")"

FIFTY=$(script fifty.sh 'for i in $(seq 50); do echo "$(fresh_issue)"; done')
t "TC-002 fifty requests of one script, each in its own \$( ), give fifty different issues" \
  distinct 50 "$(FACTORY_TEST_ISSUES=$(issues_dir) bash "$FIFTY" 2>/dev/null)"

FIVE_A=$(script a.test.sh 'for i in 1 2 3 4 5; do fresh_issue; done')
FIVE_B=$(script b.test.sh 'for i in 1 2 3 4 5; do fresh_issue; done')
# mini_suite <file>...: the files one after the other, separate processes of one suite run, as tests/run.sh runs them
mini_suite() { local d f; d=$(issues_dir); for f in "$@"; do FACTORY_TEST_ISSUES=$d bash "$f" </dev/null 2>/dev/null; done; }
t "TC-003 two test files of one suite run get ten different issues" distinct 10 "$(mini_suite "$FIVE_A" "$FIVE_B")"
t "TC-003 the same files in the other order get ten different issues too" distinct 10 "$(mini_suite "$FIVE_B" "$FIVE_A")"

# concurrent <file>...: the files at the same time, background processes of one suite run. Seen on the factory's own
# runner: two concurrent `mkdir` of one path can both succeed, while an exclusive file creation (set -C) never does.
concurrent() {
  local d f k=0; d=$(issues_dir)
  for f in "$@"; do k=$((k + 1)); FACTORY_TEST_ISSUES=$d bash "$f" </dev/null >"$d.out$k" 2>/dev/null & done
  wait; cat "$d".out*
}
for round in 1 2 3 4 5; do
  t "TC-004 two test files run at the same time never get the same issue (try $round)" distinct 10 "$(concurrent "$FIVE_A" "$FIVE_B")"
done

THREE=$(script c.test.sh 'for i in 1 2 3; do fresh_issue; done')
alone() { local out rc; out=$(env -u FACTORY_TEST_ISSUES bash "$THREE" </dev/null 2>/dev/null); rc=$?; [ "$rc" = 0 ] || { echo "exit $rc"; return 1; }; distinct 3 "$out"; }
t "TC-005 a test file run on its own, outside tests/run.sh, gets three different issues and exits 0" alone
t "TC-005 a second run on its own gets three different issues too" alone

# ---- a project with the factory installed, on a fake GitHub that knows only the issues a test prepares ----
BIN=$WORK/bin GH=$WORK/gh P=$WORK/project
mkdir -p "$BIN" "$GH"
# The fake gh: issue-<n>.json is issue n as `gh issue view --json` gives it; the bodies of the comments posted on issue
# n are appended to comments-<n>. Every call is logged, one line, to calls.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
S=$FAKE_GH
printf '%s\n' "$*" >>"$S/calls"
filter="" prev=""
for a in "$@"; do case $prev in -q|--jq) filter=$a ;; esac; prev=$a; done
out() { if [ -n "$filter" ]; then jq -r "$filter"; else cat; fi; }
comments_api='issues/([0-9]+)/comments( |$)'
if [ "$1" = api ]; then
  if [[ "$*" =~ $comments_api ]] && [[ " $* " == *" POST "* ]]; then
    n=${BASH_REMATCH[1]}; cat >>"$S/comments-$n"; echo '{"id": 1, "body": ""}' | out
  else
    case " $* " in
      *" user "*) echo '{"login": "owner"}' | out ;;
      *" -X "*|*" --method "*|*" -f "*|*" -F "*|*" --field "*|*" --raw-field "*|*" --input "*) cat >/dev/null; echo '{"id": 1, "body": ""}' | out ;;
      *) echo '[]' | out ;;
    esac
  fi
  exit 0
fi
case "$1 $2" in
  "auth status") ;;
  "repo view") echo '{"nameWithOwner": "o/r", "visibility": "PUBLIC"}' | out ;;
  "issue view")
    [ -f "$S/issue-$3.json" ] || { echo "GraphQL: Could not resolve to an issue or pull request with the number of $3." >&2; exit 1; }
    out <"$S/issue-$3.json" ;;
  "issue comment") cat >>"$S/comments-$3" ;;
  "label list") echo '[]' | out ;;
  "secret list") echo '[{"name": "FACTORY_TOKEN"}, {"name": "CLAUDE_CODE_OAUTH_TOKEN"}]' | out ;;
  "variable list"|"run list") echo '[]' | out ;;
  "pr list") [ -n "$filter" ] || echo '[]' ;;
esac
exit 0
EOF
# The fake claude: the functional specifier and the use-case writer write what their stage asks for.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
case "$2" in
  *"## Functional specifier"*)
    mkdir -p docs/specifications/cart
    printf '# Cart\n\n| FR-CART-001 | The shopper adds an item; the cart shows it. |\n' >docs/specifications/cart/functional.md
    echo "**Cart**: the items a shopper chose." >docs/GLOSSARY.md ;;
  *"## Use-case writer"*)
    mkdir -p docs/use-cases/cart; echo "UC-CART-001 covers FR-CART-001" >docs/use-cases/cart/UC-CART-001-add.md ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
for b in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$b"; done
chmod +x "$BIN"/*
git init -q --bare "$WORK/origin.git"
mkdir -p "$P/src"
(
  cd "$P" || exit 1
  G init -q -b main && echo base >src/base.txt && G add -A && G commit -q -m init
  G remote add origin "$WORK/origin.git" && G push -q origin main
  "$ROOT/install.sh" --from "$ROOT" --target "$P" >/dev/null
  cat >.factory/config.sh <<'CONF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
project_tests() { :; }
CONF
  G add -A && G commit -q -m factory && G push -q origin main
) >"$WORK/project.log" 2>&1

prepare_issue() { # prepare_issue <number>: an open issue by the owner, without labels, on the fake GitHub
  jq -n --argjson n "$1" '{number: $n, title: "Add items to the cart", body: "As a shopper I want to add items.",
    state: "OPEN", author: {login: "owner"}, comments: [], labels: []}' >"$GH/issue-$1.json"
}
factory_run() { # factory_run <log name> <issue> [factory arguments]: the output in $WORK/<log name>.log, the status in .rc
  local log=$WORK/$1.log; shift
  (cd "$P" && env -u FACTORY_EVENT PATH="$BIN:$PATH" FAKE_GH="$GH" FACTORY_TRUSTED_ACTORS=owner \
    FACTORY_LOG_DIR="$WORK/logs" FACTORY_SECURITY=0 .factory/core/bin/factory run "$@" </dev/null >"$log" 2>&1)
  echo $? >"$log.rc"
  (cd "$P" && git reset -q --hard && git clean -fdq && git switch -q main) >/dev/null 2>&1
}
names_issue() { grep -qF "issue #$2, branch ai-dev/issue-$2" "$WORK/$1.log" || { echo "the log does not name #$2:"; tail -5 "$WORK/$1.log"; return 1; }; }

echo "a fresh issue on the fake GitHub"
N=$(fresh_issue)
OTHER=$(fresh_issue)
prepare_issue "$N"
factory_run first "$N" --until spec
factory_run second "$N" --until usecases
t "TC-006 the first run reports the fresh issue (#N, branch ai-dev/issue-N)" names_issue first "$N"
t "TC-006 the run on the same fresh issue again reports it too" names_issue second "$N"
t "TC-006 the second run resumes where the first stopped: the use-case writer runs" grep -q 'agent usecases (' "$WORK/second.log"
t "TC-006 and the functional specifier does not run again" bash -c '! grep -q "agent spec (" "$1"' _ "$WORK/second.log"
t "TC-006 the check reads the factory's comment on the fresh issue" grep -qF '<!-- agent-factory -->' "$GH/comments-$N"
untouched() { # untouched <issue> <other>: a fresh issue apart from the other, with no comment and no work branch
  positive "$1" && [ "$1" != "$2" ] && [ ! -e "$GH/comments-$1" ] &&
    [ -z "$(git -C "$WORK/origin.git" for-each-ref "refs/heads/ai-dev/issue-$1")" ]
}
t "TC-006 another fresh issue, never prepared, has no comment and no work branch" untouched "$OTHER" "$N"

UNKNOWN=$(fresh_issue)
factory_run unknown "$UNKNOWN"
t "TC-007 the factory run on a fresh issue the test did not prepare fails" \
  bash -c '[[ $1 =~ ^[1-9][0-9]*$ ]] && [ "$(cat "$2")" != 0 ]' _ "$UNKNOWN" "$WORK/unknown.log.rc"
t "TC-007 its message names that fresh issue" bash -c '[ -n "$1" ] && grep -qw -- "$1" "$2"' _ "$UNKNOWN" "$WORK/unknown.log"
t "TC-007 the unknown issue is none of the prepared ones" bash -c '[ -n "$1" ] && [ "$1" != "$2" ] && [ ! -e "$3/issue-$1.json" ]' _ "$UNKNOWN" "$N" "$GH"

# ---- the guard ----
# folder <name> [<file> <content>]...: a throw-away folder of test files; prints its path
folder() { local d=$WORK/guard/$1; shift; mkdir -p "$d"; while [ $# -ge 2 ]; do printf '%s\n' "$2" >"$d/$1"; shift 2; done; echo "$d"; }
# passes_only <folder>: the guard exits 0 and prints its pass line, nothing else
passes_only() {
  local out rc; out=$(bash "$GUARD" "$1" 2>&1); rc=$?
  [ "$rc" = 0 ] && [ "$out" = "$PASS_LINE" ] || { echo "exit $rc:"; printf '%s\n' "$out"; return 1; }
}
# reports <folder> <file>:<line>...: the guard fails, and names each of these, once each
reports() {
  local d=$1 out rc e; shift
  out=$(bash "$GUARD" "$d" 2>&1); rc=$?
  [ "$rc" != 0 ] || { echo "the guard passed:"; printf '%s\n' "$out"; return 1; }
  for e in "$@"; do
    [ "$(grep -cE "(^|/)${e//./\\.}([^0-9]|$)" <<<"$out")" = 1 ] || { echo "$e is not named once:"; printf '%s\n' "$out"; return 1; }
  done
}
# reported <folder>: the file:line entries of the guard's output, in order, on one line
reported() { bash "$GUARD" "$1" 2>&1 | grep -oE '[a-z]+\.test\.(sh|mjs):[0-9]+' | tr '\n' ' '; }
says_fresh() { local out; out=$(bash "$GUARD" "$1" 2>&1); grep -qiF 'fresh issue' <<<"$out" && grep -qF 'fresh_issue' <<<"$out" || { printf '%s\n' "$out"; return 1; }; }

echo "the guard on the real tests/ folder"
t "TC-008 the guard passes on tests/ and prints only its pass line" passes_only "$ROOT/tests"
t "TC-008 run without an argument, it scans tests/ and prints only its pass line" \
  bash -c 'out=$(bash "$1" 2>&1) && [ "$out" = "$2" ] || { printf "%s\n" "$out"; exit 1; }' _ "$GUARD" "$PASS_LINE"

echo "the guard on hand-picked issues"
HEAD_LINE='#!/usr/bin/env bash'
LITERAL=$(folder literal x.test.sh "$HEAD_LINE"$'\n# a test\n'"factory $R 70")
t "TC-011 factory run with a number on line 3 of 3: the guard fails naming the file and line 3" reports "$LITERAL" x.test.sh:3
t "TC-011 it says to ask for a fresh issue and names fresh_issue" says_fresh "$LITERAL"

t "TC-012 run_factory with a number fails, naming the file and line" \
  reports "$(folder helper-rf x.test.sh "$HEAD_LINE"$'\n'"$RF 70 true --until spec")" x.test.sh:2
t "TC-012 start with a number fails, naming the file and line" \
  reports "$(folder helper-start x.test.sh "$HEAD_LINE"$'\n'"$ST 70 '{\"checks_returns\": 0}'")" x.test.sh:2
t "TC-012 full_run (ai-requests) with a number fails, naming the file and line" \
  reports "$(folder helper-full x.test.sh "$HEAD_LINE"$'\n'"$FR 70")" x.test.sh:2
t "TC-012 factory_run (launch-without-label) with a number fails, naming the file and line" \
  reports "$(folder helper-fcr x.test.sh "$HEAD_LINE"$'\n'"$FCR 70 FACTORY_EVENT=workflow_dispatch")" x.test.sh:2
t "TC-012 run_issue (components) with a number fails, naming the file and line" \
  reports "$(folder helper-ri x.test.sh "$HEAD_LINE"$'\n'"if $RI 70; then ok done; fi")" x.test.sh:2
t "TC-012 run_factory, start, full_run, factory_run and run_issue with \"\$ISSUE\" pass" \
  passes_only "$(folder helper-var x.test.sh "$HEAD_LINE"$'\n'"$RF \"\$ISSUE\" true"$'\n'"$ST \"\$ISSUE\""$'\n'"$FR \"\$ISSUE\""$'\n'"$FCR \"\$ISSUE\""$'\n'"if $RI \"\$ISSUE\"; then ok done; fi")"

form() { reports "$(folder "form-$1" x.test.sh "$HEAD_LINE"$'\n'"$2")" x.test.sh:2; }
t "TC-013 factory run with one digit is reported" form digit "factory $R 7"
t "TC-013 .factory/core/bin/factory run with three digits is reported" form path ".factory/core/bin/factory $R 123"
t "TC-013 a variable naming the factory before run is reported" form variable "bash \"\$FACTORY\" $R 70"
t "TC-013 spaces and tabs between run and the number are reported" form tabs "factory $R "$'\t'"  70"
t "TC-013 a number in double quotes is reported" form dquoted "factory $R \"70\""
t "TC-013 a number in single quotes is reported" form squoted "factory $R '70'"

t "TC-014 a .test.mjs file with factory run and a number fails, naming that file and line" \
  reports "$(folder mjs x.test.mjs "import { test } from 'node:test';"$'\n'"const command = 'factory $R 70';")" x.test.mjs:2

t "TC-015 a check title with factory run and a number fails, naming that line" \
  reports "$(folder title x.test.sh "$HEAD_LINE"$'\n'"check \"factory $R 42 refuses a draft\" true")" x.test.sh:2
t "TC-015 a comment with factory run and a number fails, naming that line" \
  reports "$(folder comment x.test.sh "$HEAD_LINE"$'\n'"# factory $R 42 refuses a draft")" x.test.sh:2
t "TC-015 an echo message with factory run and a number fails, naming that line" \
  reports "$(folder echo x.test.sh "$HEAD_LINE"$'\n'"echo \"factory $R 42 refuses a draft\"")" x.test.sh:2

TWO=$(folder two a.test.sh "$HEAD_LINE"$'\n'"factory $R 70"$'\n'"echo between"$'\n'"$RF 71 true" \
  b.test.sh "$HEAD_LINE"$'\n'"echo first"$'\n'"factory $R 72")
t "TC-016 three offending lines in two files: three entries, by file then line, each once" \
  test "$(reported "$TWO")" = "a.test.sh:2 a.test.sh:4 b.test.sh:3 "

echo "the guard on numbers that are not the issue of a run"
t "TC-017 factory run with a word, an empty string or nothing passes" passes_only "$(folder not-numbers x.test.sh "$HEAD_LINE"$'\n'"factory $R abc"$'\n'"factory $R \"\""$'\n'"factory $R"$'\n'"factory $R \"\$ISSUE\"")"
t "TC-018 a dependency, queue fixture, pull request, run id, comment id and duration pass" passes_only "$(folder data x.test.sh \
  "$HEAD_LINE"$'\n'"body='Depends on #60'"$'\n'"echo '[{\"number\": 12, \"labels\": [\"factory:spec\"]}]' >queue.json"$'\n'"gh pr view 45"$'\n'"gh run rerun 987654"$'\n'"gh api repos/o/r/issues/comments/31"$'\n'"sleep 30"$'\n'"factory $R \"\$ISSUE\" --timeout 30")"

FIXED=$(folder fixed x.test.sh "$HEAD_LINE"$'\n# a test\n'"factory $R \"\$ISSUE\"")
t "TC-019 the offending line, its number replaced by a fresh-issue variable, passes with only the pass line" passes_only "$FIXED"

t "TC-020 a folder without test files passes with only the pass line" passes_only "$(folder empty)"
UNREADABLE=$(folder unreadable); ln -s "$WORK/nowhere" "$UNREADABLE/x.test.sh"
t "TC-020 a test file that cannot be read fails, naming the file" \
  bash -c 'out=$(bash "$1" "$2" 2>&1) && { echo "passed: $out"; exit 1; }; grep -qF x.test.sh <<<"$out" || { echo "$out"; exit 1; }' _ "$GUARD" "$UNREADABLE"
t "TC-020 a folder that does not exist fails" bash -c '! bash "$1" "$2" >/dev/null 2>&1' _ "$GUARD" "$WORK/guard/missing"

# ---- documentation ----
echo "documentation and changelog"
# section <file> <heading>: the lines of the ## section with that heading
section() { awk -v h="## $2" '$0 == h {on = 1; next} on && /^## / {exit} on' "$1"; }
DEV=$(section README.md Development)
t "TC-022 README.md's Development section names fresh_issue, the helper that gives a fresh issue" grep -qF 'fresh_issue' <<<"$DEV"
t "TC-022 and says that hand-picked issue numbers fail the offline tests" \
  bash -c 'grep -iE "(hand-picked|by hand|literal|number written).*fail|fail.*(hand-picked|by hand)" <<<"$1" | grep -qiE "offline tests|tests/run\.sh"' _ "$DEV"
t "TC-022 the helper it names exists in tests/" bash -c 'source "$1" && declare -F fresh_issue' _ "$HELPER"

# changelog_entry: the entries of the changelog, one per line, that note fresh fake issues and the refusal of hand-picked
# numbers with #127 or #128. A change's entry is its fragment changelog.d/<issue>.md until the daily release moves it
# into CHANGELOG.md, so both are read together: each release section of CHANGELOG.md and each fragment is one entry.
changelog_entry() {
  local files=(CHANGELOG.md) f
  for f in changelog.d/*.md; do [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && files+=("$f"); done
  awk 'FNR == 1 || /^## / {if (s != "") print s; s = $0; next} {s = s " " $0} END {if (s != "") print s}' "${files[@]}" |
    grep -iE 'fresh' | grep -iE 'hand-picked|by hand' | grep -iE 'offline tests|tests/run\.sh' | grep -E '#12[78]([^0-9]|$)'
}
t "TC-023 the changelog (CHANGELOG.md and changelog.d/) has an entry: tests get fresh fake issues, hand-picked numbers fail the offline tests (#127/#128)" \
  bash -c 'test -n "$1"' _ "$(changelog_entry)"
t "TC-024 the guard's failure message names fresh_issue, the helper the README names" \
  bash -c 'grep -qF fresh_issue <<<"$2" && bash "$1" "$3" 2>&1 | grep -qF fresh_issue' _ "$GUARD" "$DEV" "$LITERAL"

# In the copies of tests/changelog-checks.test.sh only the changelog matters: the suite runs below, minutes long, read
# none of it, and the outer suite makes them.
if [ "${FACTORY_NESTED_RUN:-}" = 1 ]; then
  printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
  [ "$FAILS" -eq 0 ]
  exit
fi

# ---- the suite runner, in small copies of the repository ----
# The whole suite never runs here (tests/run.sh runs this file): each copy holds every file of the repository but the
# test files, apart from those named, plus two placeholder test files that pass (one for the shell step, one for the
# node step), so its tests/run.sh takes seconds, or only the time of the named files.
# small_copy <dir> [tests/<file>]...: such a copy, as a git repository of its own on main
small_copy() {
  local dir=$1; shift
  local keep=" $* "
  mkdir -p "$dir"
  git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do
      [ -f "$ROOT/$f" ] || continue
      case $f in tests/*.test.sh | tests/*.test.mjs) [[ $keep == *" $f "* ]] || continue ;; esac
      printf '%s\0' "$f"
    done |
    tar -C "$ROOT" --null -T - -cf - | tar -C "$dir" -xf -
  printf '%s\necho "  ok   a placeholder"\n' "$HEAD_LINE" >"$dir/tests/zz-ok.test.sh"
  printf "import { test } from 'node:test';\ntest('a placeholder', () => {});\n" >"$dir/tests/zz-ok.test.mjs"
  (cd "$dir" && G init -q -b main && G add -A && G commit -q -m copy) >/dev/null 2>&1
}
# suite <copy> <log> [VAR=value...]: the copy's tests/run.sh; the status in <log>.rc. The outer suite lints already, so
# the lint step of the copy runs true instead (SHELLCHECK=true).
suite() {
  local dir=$1 log=$2; shift 2
  (cd "$dir" && env -u FACTORY_TEST_ISSUES SHELLCHECK=true "$@" bash tests/run.sh </dev/null >"$log" 2>&1)
  echo $? >"$log.rc"
}
# passed <log> / failed <log>: the suite run of that log exited 0 / not 0
show() { echo "exit $(cat "$1.rc"):"; grep -E 'FAIL|^==|passed, [0-9]+ failed' "$1" | tail -30; }
passed() { [ "$(cat "$1.rc")" = 0 ] || { show "$1"; return 1; }; }
failed() { [ "$(cat "$1.rc")" != 0 ] || { show "$1"; return 1; }; }
# file_summary <log> <test file name>: the summary line of that file's part of a suite run
file_summary() { awk -v h="== tests/$2.test.sh" '$0 == h {on = 1; next} on && /^== / {exit} on && /^[0-9]+ passed, [0-9]+ failed$/ {s = $0} END {print s}' "$1"; }
# runs_before <log> <a> <b>: the suite ran test file a before test file b
runs_before() {
  local a b; a=$(grep -nxF "== tests/$2.test.sh" "$1" | cut -d: -f1); b=$(grep -nxF "== tests/$3.test.sh" "$1" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}

echo "a hand-picked issue in the suite runner"
# The planted file passes when run, so only the guard step of tests/run.sh can fail the suite on it.
HANDPICKED=$WORK/copy-handpicked; small_copy "$HANDPICKED"
PLANTED=$HANDPICKED/tests/zz-tmp.test.sh
printf '%s\n# a test that picks its fake issue by hand\necho "factory %s 70"\n' "$HEAD_LINE" "$R" >"$PLANTED"
suite "$HANDPICKED" "$WORK/suite-handpicked.log"
t "TC-021 the planted test file itself passes when run" bash "$PLANTED"
t "TC-021 tests/run.sh fails when a test file picks its fake issue by hand" failed "$WORK/suite-handpicked.log"
t "TC-021 its output names tests/zz-tmp.test.sh and line 3" grep -qE '(^|[^[:alnum:]_/.-])tests/zz-tmp\.test\.sh:3([^0-9]|$)' "$WORK/suite-handpicked.log"
rm -f "$PLANTED"
suite "$HANDPICKED" "$WORK/suite-removed.log"
t "TC-021 once the file is removed, tests/run.sh passes again" passed "$WORK/suite-removed.log"

# The scenarios that shared an issue before this change: 27 and 24 in tests/checks.test.sh and tests/e2e.test.sh,
# 60 twice in tests/e2e.test.sh (#79 TC-012, #87 TC-034). Only the changed files run, in one pass of the suite runner
# that holds both orders: checks, then e2e, then checks again under a name the runner sorts after e2e
# (zz-checks-again). The other files that run the factory on an issue run once in the same pass, so their checks are
# counted as they run.
echo "the test files that shared an issue, in the suite runner, in both orders"
PAIR=$WORK/copy-pair
small_copy "$PAIR" tests/checks.test.sh tests/e2e.test.sh tests/progress-comment.test.sh tests/log-groups.test.sh \
  tests/run-summary.test.sh tests/launch-without-label.test.sh tests/components.test.sh tests/ai-requests.test.sh
cp "$PAIR/tests/checks.test.sh" "$PAIR/tests/zz-checks-again.test.sh"
suite "$PAIR" "$WORK/suite.log"
t "TC-009 tests/run.sh passes with the test files that shared an issue, in both orders" passed "$WORK/suite.log"
t "TC-009 no check of it fails" bash -c '! grep -E "^ *FAIL " "$1"' _ "$WORK/suite.log"
t "TC-009 the guard step ran in it and passed" grep -qxF "$PASS_LINE" "$WORK/suite.log"

echo "the scenarios that shared an issue, in both orders"
t "TC-010 checks runs before e2e" runs_before "$WORK/suite.log" checks e2e
t "TC-010 and again after it: e2e runs before checks" runs_before "$WORK/suite.log" e2e zz-checks-again
# The checks of each file before this change, measured on main: their count stays. #180 added 7 checks to
# tests/e2e.test.sh (TC-025) and 83 to tests/checks.test.sh (its log fetch retries). #242 added 8 checks to
# tests/e2e.test.sh (TC-127) and 53 to tests/checks.test.sh (TC-105 to TC-107, TC-116 to TC-119, TC-122 to TC-126).
# #112 added 32 checks to tests/e2e.test.sh (TC-007 to TC-009, TC-012, TC-013, TC-020, TC-021, TC-025) and 3 to
# tests/progress-comment.test.sh (TC-011).
t "TC-010 tests/e2e.test.sh, after checks, makes its 174 checks and all pass" test "$(file_summary "$WORK/suite.log" e2e)" = "174 passed, 0 failed"
t "TC-010 tests/checks.test.sh, before e2e, makes its 266 checks and all pass" test "$(file_summary "$WORK/suite.log" checks)" = "266 passed, 0 failed"
t "TC-010 tests/checks.test.sh, after e2e, makes its 266 checks and all pass" test "$(file_summary "$WORK/suite.log" zz-checks-again)" = "266 passed, 0 failed"
for fc in progress-comment:295 log-groups:79 run-summary:105 launch-without-label:27 components:32 ai-requests:93; do
  f=${fc%%:*} n=${fc#*:}
  t "TC-010 tests/$f.test.sh makes its $n checks and all pass" test "$(file_summary "$WORK/suite.log" "$f")" = "$n passed, 0 failed"
done

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
