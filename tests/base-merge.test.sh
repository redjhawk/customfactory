#!/usr/bin/env bash
# #197 (FR-BASEMERGE-001 to FR-BASEMERGE-010): the merge of the base branch after the TDD red commit keeps both sides
# of a conflict where the change and the base branch only added lines to a locked file, the change's lines first; it
# still stops for the owner (merge-conflict) when a side removed or changed a line of the common version.
# Offline: each case has its own bare origin and clone, the real factory (.factory/core/bin/factory run), and stubs for
# `gh` (it keeps each issue's comments) and `claude` (the merge agent records the files it was given and writes a fixed
# text; the developer writes src/cart.txt). Blocks are those of the three-way merge with the common version (diff3).
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# A progress comment: first line the factory marker, second line the progress marker.
# shellcheck disable=SC2089,SC2090 # a jq expression, used as such
ISPROG='(.body | split("\n") | (.[0] == "<!-- agent-factory -->") and ((.[1] // "") | startswith("<!-- factory-progress ")))'

# ---- stubs ----
BIN=$WORK/bin; mkdir -p "$BIN"; PCDIR=$WORK/pc; mkdir -p "$PCDIR"; export PCDIR
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; chmod +x "$BIN/$t"; done
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
# Stub gh. Each issue's comments are in $PCDIR/comments-<issue>.json ([{id, body}]).
P=$PCDIR
store() { printf '%s/comments-%s.json' "$P" "$1"; }
next() { local f="$P/$1" n; n=$(cat "$f" 2>/dev/null || echo "$2"); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
add() {
  local f id; f=$(store "$1"); [ -s "$f" ] || echo '[]' >"$f"; id=$(next comment-id 5000)
  jq --argjson id "$id" --arg b "$2" '. + [{id: $id, body: $b}]' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; echo "$id"
}
issue_of_comment() {
  local f; for f in "$P"/comments-*.json; do
    [ -e "$f" ] || continue
    if jq -e --argjson id "$1" 'any(.[]; .id == $id)' "$f" >/dev/null; then f=${f##*/comments-}; echo "${f%.json}"; return 0; fi
  done; return 1
}
if [ "$1" = api ]; then
  shift; method="" path="" body="" has_body=0 filter=""
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift ;;
      -F|-f|--field|--raw-field)
        case $2 in body=@-) body=$(cat); has_body=1 ;; body=@*) body=$(cat "${2#body=@}"); has_body=1 ;; body=*) body=${2#body=}; has_body=1 ;; esac
        shift ;;
      --input) if [ "$2" = - ]; then body=$(jq -r '.body // ""'); else body=$(jq -r '.body // ""' "$2"); fi; has_body=1; shift ;;
      -q|--jq) filter=$2; shift ;;
      -H|--header|-t|--template|--cache|--hostname|-p|--preview) shift ;;
      -*) ;;
      *) [ -n "$path" ] || path=${1#/} ;;
    esac
    shift
  done
  if [ -z "$method" ]; then if [ "$has_body" = 1 ]; then method=POST; else method=GET; fi; fi
  out='{}'
  if [[ $path =~ issues/([0-9]+)/comments$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$method" = GET ]; then out=$(cat "$(store "$n")" 2>/dev/null || echo '[]')
    else id=$(add "$n" "$body"); out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}'); fi
  elif [[ $path =~ issues/comments/([0-9]+)$ ]]; then
    id=${BASH_REMATCH[1]}
    if ! n=$(issue_of_comment "$id"); then echo '{"message":"Not Found"}'; echo "HTTP 404: Not Found" >&2; exit 1; fi
    f=$(store "$n")
    case $method in
      PATCH|POST|PUT)
        jq --argjson id "$id" --arg b "$body" 'map(if .id == $id then .body = $b else . end)' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
        out=$(jq -cn --argjson id "$id" --arg b "$body" '{id: $id, body: $b}') ;;
      DELETE) jq --argjson id "$id" 'map(select(.id != $id))' "$f" >"$f.tmp" && mv "$f.tmp" "$f"; out='' ;;
      *) out=$(jq -c --argjson id "$id" '.[] | select(.id == $id)' "$f") ;;
    esac
  elif [[ $path =~ issues/[0-9]+/sub_issues ]]; then if [ "$method" = GET ]; then out='[]'; fi
  elif [[ $path =~ issues/[0-9]+/parent$ ]]; then exit 1
  elif [[ $path =~ issues/([0-9]+)$ ]]; then out=$(jq -cn --argjson n "${BASH_REMATCH[1]}" '{id: 900, number: $n}')
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; elif [ -n "$out" ]; then printf '%s\n' "$out"; fi
  exit 0
fi
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "issue view")
    n=$3
    if [[ " $* " == *" number,title,body,author,comments "* ]]; then
      jq -cn --argjson n "$n" '{number: $n, title: "Add items to the cart", body: "As a shopper I want to add items.", author: {login: "owner"}, comments: []}'
    elif [[ " $* " == *" body,author "* ]]; then echo '{"body": "As a shopper I want to add items.", "author": {"login": "owner"}}'
    elif [[ " $* " == *" title "* ]]; then echo "Add items to the cart"
    elif [[ " $* " == *" state "* ]]; then echo OPEN
    fi ;;
  "issue comment")
    n=$3; body=""; shift 3
    while [ $# -gt 0 ]; do case $1 in --body-file) if [ "$2" = - ]; then body=$(cat); else body=$(cat "$2"); fi; shift ;; --body|-b) body=$2; shift ;; esac; shift; done
    add "$n" "$body" >/dev/null ;;
  "issue create") echo "https://github.com/owner/repo/issues/999" ;;
  "pr create") echo "https://github.com/owner/repo/pull/12" ;;
  "pr view") echo OPEN ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
# Stub agent. PC_MODE: mergemarkers (the merge agent writes conflict markers), mergenoop (it changes nothing).
# The merge agent appends the files it was given (sorted, one call per line) to $PCDIR/merge-<issue>, then writes
# "resolved by the merge agent" to each. The developer writes "implemented round<n>" to src/cart.txt, n counting its
# runs on the issue. The test author writes tests/cart.test.sh.
prompt=$2
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
issue=$(grep -oE 'issue-[0-9]+' <<<"$change" | head -1); issue=${issue#issue-}
has() { [[ " ${PC_MODE:-} " == *" $1 "* ]]; }
count() { local f="$PCDIR/count-$issue-$1" n; n=$(cat "$f" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$f"; echo "$n"; }
case "$prompt" in
  *"## Merge conflict resolver"*)
    files=$(sed -n 's/^- Merging .* stopped on conflicts in: //p' <<<"$prompt" | head -1)
    # shellcheck disable=SC2086
    printf '%s\n' $files | sort | paste -sd' ' >>"$PCDIR/merge-$issue"
    for f in $files; do
      if has mergenoop; then :
      elif has mergemarkers; then printf '<<<<<<< ours\nx\n=======\ny\n>>>>>>> theirs\n' >"$f"
      else echo "resolved by the merge agent" >"$f"; fi
    done ;;
  *"## Developer"*)
    n=$(count implement)
    mkdir -p src; echo "implemented round$n" >src/cart.txt ;;
  *"## Test author"*)
    mkdir -p tests; printf '# TC-001 the cart shows the added item\ngrep -q implemented src/cart.txt\n' >tests/cart.test.sh ;;
esac
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

# ---- the template repository: the factory installed, a flat project ----
git init -q --bare -b main "$WORK/template.git"
T=$WORK/template; mkdir -p "$T/src"; cd "$T"
G init -q -b main; echo base >src/base.txt; G add -A; G commit -q -m init
G remote add origin "$WORK/template.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$T" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='^tests/.*\.test\.sh$'
FACTORY_LOCKED_EXTRA=("tests/fixtures/*")
project_tests() { local t; for t in tests/*.test.sh; do [ -e "$t" ] || continue; bash "$t" >/dev/null 2>&1 || return 1; done; }
EOF
G add -A; G commit -q -m factory; G push -q origin main

# ---- helpers: one case ----
# new_case: a fresh issue I, its own origin and clone R (the current directory), change folder C, work branch BR.
I="" R="" C="" BR="" OLD_HEAD="" MAIN_HEAD="" MODE="" RC=0 LOG="" AFTER_STATUS="" AFTER_MERGING=""
new_case() {
  I=$(fresh_issue)
  git clone -q --bare "$WORK/template.git" "$WORK/origin-$I.git"
  R=$WORK/repo-$I; git clone -q "$WORK/origin-$I.git" "$R"; cd "$R"
  C="docs/changes/2026-12-01-1200-issue-$I-add-items-to-the-cart"; BR="ai-dev/issue-$I"; MODE=""
}
# put <path> <content>: writes the content (printf %b escapes); - deletes the file.
put() {
  if [ "$2" = - ]; then G rm -q -f -- "$1"; else mkdir -p "$(dirname "$1")"; printf '%b' "$2" >"$1"; fi
}
# on_main <message> [<path> <content>]...: a commit on main, pushed. MAIN_HEAD is main after it.
on_main() {
  local m=$1; shift
  G switch -q main
  while [ $# -gt 0 ]; do put "$1" "$2"; shift 2; done
  G add -A; G commit -q -m "$m"; G push -q origin main
  MAIN_HEAD=$(git rev-parse main)
}
# change_branch <stage> <commit message> [<path> <content>]...: the work branch with state.json at <stage>, pushed.
# OLD_HEAD is its head.
change_branch() {
  local stage=$1 m=$2; shift 2
  G switch -q -c "$BR" main; mkdir -p "$C"
  while [ $# -gt 0 ]; do put "$1" "$2"; shift 2; done
  printf '{"issue": %s, "stage": "%s", "round": 0, "series_start": 0, "pr": ""}\n' "$I" "$stage" >"$C/state.json"
  printf '| TC-001 | FR-CART-001 | x |\n' >"$C/testcases.md"
  G add -A
  if [ "$stage" = implement ]; then
    # tests.lock as the red gate writes it: the test files the change touched, and the FACTORY_LOCKED_EXTRA files.
    local locked
    locked=$( { git diff --cached --name-only --diff-filter=d main; compgen -G 'tests/fixtures/*' || true; } |
      grep -E '^tests/.*\.test\.sh$|^tests/fixtures/' | sort -u || true)
    # shellcheck disable=SC2086
    [ -z "$locked" ] || sha256sum $locked >"$C/tests.lock"
    G add -A
  fi
  G commit -q -m "$m"; G push -q origin "$BR"
  OLD_HEAD=$(git rev-parse HEAD)
  G switch -q main; G branch -q -D "$BR"
}
# past_red [<path> <content>]...: the change past its TDD red commit, next at the implementation round.
past_red() { change_branch implement "test: failing tests for #$I (TDD red)" "$@"; }
# run_factory [factory arguments]: the factory on issue I. Log in LOG, exit status in RC; the working tree's state
# (git status, MERGE_HEAD) right after the run in AFTER_STATUS and AFTER_MERGING.
run_factory() {
  LOG=$WORK/run-$I-$RANDOM.log; RC=0
  env PC_MODE="$MODE" FACTORY_LOG_DIR="$WORK/logs/$I" FACTORY_SECURITY=0 .factory/core/bin/factory run "$I" "$@" >"$LOG" 2>&1 </dev/null || RC=$?
  [ -z "${BM_DEBUG:-}" ] || grep -E 'merge conflict|ERROR|stopped' "$LOG" >&2 || true # BM_DEBUG=1: the run's verdict
  AFTER_STATUS=$(git status --porcelain)
  AFTER_MERGING=$(git rev-parse -q --verify MERGE_HEAD || true)
  git merge --abort >/dev/null 2>&1 || true
  git reset -q --hard; git clean -fdq
  git fetch -q origin
}

# ---- helpers: reading the result ----
at_branch() { git show "origin/$BR:$1"; }                      # a file on the pushed work branch
merges() { git rev-list --merges "origin/$BR"; }                # its merge commits, newest first
stage_now() { at_branch "$C/state.json" | jq -r .stage; }
merge_calls() { cat "$PCDIR/merge-$I" 2>/dev/null || true; }   # one line per merge agent run: its files
dev_calls() { cat "$PCDIR/count-$I-implement" 2>/dev/null || echo 0; }
comments() { cat "$PCDIR/comments-$I.json" 2>/dev/null || echo '[]'; }
progress() { comments | jq -r "[.[] | select($ISPROG)] | last | .body // \"\""; }
stop_bodies() { comments | jq -r '.[] | select(.body | split("\n") | .[1] // "" | startswith("<!-- factory-stop ")) | .body'; }
stop_body() { comments | jq -r '[.[] | select(.body | split("\n") | .[1] // "" | startswith("<!-- factory-stop "))] | last | .body // ""'; }

file_is() { [ "$(at_branch "$1")" = "$(printf '%b' "$2")" ]; }  # file_is <path> <content>
no_markers() { ! at_branch "$1" | grep -qE '^(<<<<<<<|=======|>>>>>>>|\|\|\|\|\|\|\|)'; }
no_merge_agent() { [ -z "$(merge_calls)" ]; }
not_stopped() { [ -z "$(stop_bodies)" ] && [ "$RC" = 0 ]; }
went_on() { [ "$RC" = 0 ] && [ "$(stage_now)" = pr ]; }       # the implementation round passed its gate
stopped_merge_conflict() { [ "$RC" = 0 ] && grep -qF '"reason":"merge-conflict"' <<<"$(stop_body)"; }
no_merge_conflict_stop() { ! stop_bodies | grep -qF '"reason":"merge-conflict"'; }
stop_names() { grep -qF -- "$1" <<<"$(stop_body)"; }            # stop_names <path>
# changed_lines_line: the line of the stop comment that says a side changed existing test lines
changed_lines_line() { stop_body | grep -iF 'changed existing test lines'; }
changed_lines_names() { local l f; l=$(changed_lines_line) || return 1; for f in "$@"; do grep -qF -- "$f" <<<"$l" || return 1; done; }
changed_lines_omits() { local l; l=$(changed_lines_line) || return 1; ! grep -qF -- "$1" <<<"$l"; }
# nothing_committed <path> <the change's content>: no merge commit, main not merged, the file as the change had it,
# the working tree clean and no merge in progress after the run.
nothing_committed() {
  [ -z "$(merges)" ] && ! git merge-base --is-ancestor "$MAIN_HEAD" "origin/$BR" && file_is "$1" "$2" &&
    [ -z "$AFTER_STATUS" ] && [ -z "$AFTER_MERGING" ]
}
# log_kept_both <path>: a line of the run's log names the file as merged keeping both sides
log_kept_both() { grep -F -- "$1" "$LOG" | grep -qi 'keeping both sides'; }
log_never_kept_both() { ! grep -qi 'keeping both sides' "$LOG"; }
progress_names() { local b f; b=$(progress); grep -qi 'both sides' <<<"$b" || return 1; for f in "$@"; do grep -qF -- "$f" <<<"$b" || return 1; done; }
progress_never_kept_both() { local b; b=$(progress); [ -n "$b" ] && ! grep -qi 'both sides' <<<"$b"; }
# lock_matches <commit>: every entry of tests.lock in that commit is the hash of the file in that commit, and the
# lock lists <path>.
lock_matches() {
  local commit=$1 lock hash f
  lock=$(git show "$commit:$C/tests.lock") || return 1
  grep -qE "  $2\$" <<<"$lock" || return 1
  while read -r hash f; do
    [ "$(git show "$commit:$f" | sha256sum | cut -d' ' -f1)" = "$hash" ] || return 1
  done <<<"$lock"
}
parents_are() { # parents_are <merge commit>: two parents, the change's (from its old head) and main's head
  local p; read -ra p <<<"$(git rev-list --parents -n 1 "$1")"
  [ "${#p[@]}" = 3 ] && [ "${p[2]}" = "$MAIN_HEAD" ] && git merge-base --is-ancestor "$OLD_HEAD" "${p[1]}"
}
subject_is() { [ "$(git log -1 --format=%s "$1")" = "$2" ]; }

# ==== additions on both sides: kept, the change's lines first ====
echo "additions on both sides at the end of a locked test file (TC-001, TC-005)"
new_case
on_main "ancestor" tests/priority-migration.test.sh '# priority migration\n# case A\n'
past_red tests/priority-migration.test.sh '# priority migration\n# case A\n# case 158 one\n# case 158 two\n'
on_main "main appends #157" tests/priority-migration.test.sh '# priority migration\n# case A\n# case 157 one\n# case 157 two\n'
run_factory --until implement
check "TC-001 the file holds case A, then the change's two lines, then main's two lines" \
  file_is tests/priority-migration.test.sh '# priority migration\n# case A\n# case 158 one\n# case 158 two\n# case 157 one\n# case 157 two\n'
check "TC-001 no conflict marker is left in the file" no_markers tests/priority-migration.test.sh
check "TC-001 the merge agent did not run" no_merge_agent
check "TC-001 the run did not stop" not_stopped
M=$(merges | head -1)
check "TC-005 the merge is a commit with two parents: the change's head and main's" parents_are "${M:-none}"
check "TC-005 that merge commit is the test reference (its subject is the one test_ref reads)" \
  subject_is "${M:-none}" "chore(factory): merge main into #$I (tests relocked)"
check "TC-005 tests.lock in the merge commit is recomputed: it matches the merged test file" lock_matches "${M:-none}" tests/priority-migration.test.sh
check "TC-005 the run went on to the implementation agent" test "$(dev_calls)" -ge 1
check "TC-005 the green gate (lock check and suite) passed: the stage moved on to pr" went_on

echo "additions on both sides around an unchanged line, and a separate edit by main (TC-002)"
new_case
on_main "ancestor" tests/around.test.sh '# h1\n# h2\n# keep\n# t1\n# t2\n# t3\n# t4\n# t5\n'
past_red tests/around.test.sh '# h1\n# h2\n# c1\n# keep\n# c2\n# t1\n# t2\n# t3\n# t4\n# t5\n'
on_main "main inserts around keep and edits t5" tests/around.test.sh '# h1\n# h2\n# m1\n# keep\n# m2\n# t1\n# t2\n# t3\n# t4\n# main edit\n'
run_factory --until implement
# Git shows one block holding "keep"; against the common version it is two insertions, before and after it.
check "TC-002 each place holds the change's line then main's, keep once, main's separate edit once" \
  file_is tests/around.test.sh '# h1\n# h2\n# c1\n# m1\n# keep\n# c2\n# m2\n# t1\n# t2\n# t3\n# t4\n# main edit\n'
check "TC-002 the merge agent did not run" no_merge_agent

echo "two separate blocks of additions in one locked test file (TC-003)"
new_case
on_main "ancestor" tests/two.test.sh '# top\n# case A\n# s1\n# s2\n# s3\n# s4\n# s5\n# case B\n'
past_red tests/two.test.sh '# top\n# case A\n# c1\n# s1\n# s2\n# s3\n# s4\n# s5\n# case B\n# c2\n'
on_main "main adds at both places" tests/two.test.sh '# top\n# case A\n# m1\n# s1\n# s2\n# s3\n# s4\n# s5\n# case B\n# m2\n'
run_factory --until implement
check "TC-003 both blocks hold the change's line then main's" \
  file_is tests/two.test.sh '# top\n# case A\n# c1\n# m1\n# s1\n# s2\n# s3\n# s4\n# s5\n# case B\n# c2\n# m2\n'
check "TC-003 no conflict marker is left in the file" no_markers tests/two.test.sh
check "TC-003 the run did not stop" not_stopped

echo "additions on both sides in a locked test file with CRLF line endings (TC-001, TC-002)"
# git writes the conflict markers of a CRLF file with CRLF endings: they are still markers, and every CR is kept.
new_case
on_main "ancestor" tests/crlf.test.sh '# head\r\n# case A\r\n'
past_red tests/crlf.test.sh '# head\r\n# case A\r\n# case 158\r\n'
on_main "main appends #157" tests/crlf.test.sh '# head\r\n# case A\r\n# case 157\r\n'
run_factory --until implement
check "TC-001 CRLF: the file holds case A, the change's line then main's, each line ending in CRLF" \
  file_is tests/crlf.test.sh '# head\r\n# case A\r\n# case 158\r\n# case 157\r\n'
check "TC-002 CRLF: no conflict marker is left in the file" no_markers tests/crlf.test.sh
check "TC-001 CRLF: the merge agent did not run" no_merge_agent
check "TC-001 CRLF: the run went on" went_on

echo "additions on both sides in a locked test file holding a data line equal to a marker (TC-001, TC-002)"
# The common version and the change's added lines each hold a line "=======" (a heredoc): data, not a marker.
new_case
on_main "ancestor" tests/eq.test.sh '# head\ncat >/dev/null <<X\n=======\nX\n# case A\n'
past_red tests/eq.test.sh '# head\ncat >/dev/null <<X\n=======\nX\n# case A\ncat >/dev/null <<Y\n=======\nY\n'
on_main "main appends #157" tests/eq.test.sh '# head\ncat >/dev/null <<X\n=======\nX\n# case A\n# case 157\n'
run_factory --until implement
check "TC-002 marker-like data: both '=======' lines are kept, the change's lines then main's" \
  file_is tests/eq.test.sh '# head\ncat >/dev/null <<X\n=======\nX\n# case A\ncat >/dev/null <<Y\n=======\nY\n# case 157\n'
check "TC-001 marker-like data: the merge agent did not run" no_merge_agent
check "TC-001 marker-like data: the run did not stop" not_stopped
check "TC-001 marker-like data: the run went on" went_on

echo "additions on both sides in a FACTORY_LOCKED_EXTRA file (TC-004)"
new_case
on_main "ancestor" tests/fixtures/list.txt 'alpha\n' tests/a.test.sh '# a\n'
past_red tests/fixtures/list.txt 'alpha\nfrom change\n' tests/a.test.sh '# a\n# change case\n'
on_main "main appends" tests/fixtures/list.txt 'alpha\nfrom main\n'
run_factory --until implement
check "TC-004 the locked-extra file holds the change's line then main's" file_is tests/fixtures/list.txt 'alpha\nfrom change\nfrom main\n'
check "TC-004 the merge agent did not run" no_merge_agent
check "TC-004 the run went on" went_on

echo "two locked test files kept by both sides: the log and the progress comment (TC-006)"
new_case
on_main "ancestor" tests/a.test.sh '# a\n' tests/b.test.sh '# b\n'
past_red tests/a.test.sh '# a\n# change a\n' tests/b.test.sh '# b\n# change b\n'
on_main "main appends" tests/a.test.sh '# a\n# main a\n' tests/b.test.sh '# b\n# main b\n'
run_factory --until implement
check "TC-006 a line of the run's log names tests/a.test.sh as merged keeping both sides" log_kept_both tests/a.test.sh
check "TC-006 a line of the run's log names tests/b.test.sh as merged keeping both sides" log_kept_both tests/b.test.sh
check "TC-006 the progress comment says both sides were kept and names both files" progress_names tests/a.test.sh tests/b.test.sh

echo "a merge without conflicts (TC-007)"
new_case
on_main "ancestor" tests/a.test.sh '# a\n'
past_red tests/a.test.sh '# a\n# change a\n'
on_main "main adds another file" src/other.txt 'other\n'
run_factory --until implement
check "TC-007 the run went on" went_on
check "TC-007 the log mentions no file merged keeping both sides" log_never_kept_both
check "TC-007 the progress comment mentions none" progress_never_kept_both

# ==== a side changed or removed a line of the common version: the owner decides ====
echo "both sides extended the same list line (TC-008)"
new_case
on_main "ancestor" tests/list.test.sh 'tests=(a b)\n'
past_red tests/list.test.sh 'tests=(a b c)\n'
on_main "main extends the list" tests/list.test.sh 'tests=(a b d)\n'
run_factory --until implement
check "TC-008 the run stops with merge-conflict" stopped_merge_conflict
check "TC-008 the stop comment names the file and says a side changed existing test lines" changed_lines_names tests/list.test.sh
check "TC-008 nothing of the merge is committed, the tree is clean and no merge is in progress" nothing_committed tests/list.test.sh 'tests=(a b c)\n'
check "TC-008 the merge agent did not run" no_merge_agent

echo "the change adds a case below a helper that main rewrote (TC-009)"
new_case
on_main "ancestor" tests/helper.test.sh '# head\nhelper() { echo old; }\n# tail\n'
past_red tests/helper.test.sh '# head\nhelper() { echo old; }\n# case 158\n# tail\n'
on_main "main rewrites the helper" tests/helper.test.sh '# head\nhelper() { echo new; }\n# tail\n'
run_factory --until implement
check "TC-009 the run stops with merge-conflict" stopped_merge_conflict
check "TC-009 the stop comment names the file and says a side changed existing test lines" changed_lines_names tests/helper.test.sh
check "TC-009 nothing of the merge is committed" nothing_committed tests/helper.test.sh '# head\nhelper() { echo old; }\n# case 158\n# tail\n'

echo "one side removed a line of the common version, the other added next to it (TC-010)"
new_case
on_main "ancestor" tests/removed.test.sh '# head\n# old case\n# tail\n'
past_red tests/removed.test.sh '# head\n# tail\n'
on_main "main adds next to it" tests/removed.test.sh '# head\n# old case\n# case 157\n# tail\n'
run_factory --until implement
check "TC-010 the change removed the line: the run stops with merge-conflict" stopped_merge_conflict
check "TC-010 the change removed the line: the stop comment names the file" stop_names tests/removed.test.sh
check "TC-010 the change removed the line: nothing of the merge is committed" nothing_committed tests/removed.test.sh '# head\n# tail\n'
new_case
on_main "ancestor" tests/removed.test.sh '# head\n# old case\n# tail\n'
past_red tests/removed.test.sh '# head\n# old case\n# case 158\n# tail\n'
on_main "main removes the line" tests/removed.test.sh '# head\n# tail\n'
run_factory --until implement
check "TC-010 main removed the line: the run stops with merge-conflict" stopped_merge_conflict
check "TC-010 main removed the line: the stop comment names the file" stop_names tests/removed.test.sh
check "TC-010 main removed the line: nothing of the merge is committed" nothing_committed tests/removed.test.sh '# head\n# old case\n# case 158\n# tail\n'

echo "one file, a block of additions and a block where main changed a line (TC-011)"
new_case
on_main "ancestor" tests/mixed.test.sh '# top\n# case A\n# s1\n# s2\n# s3\n# s4\n# s5\nhelper() { echo old; }\n'
past_red tests/mixed.test.sh '# top\n# case A\n# c1\n# s1\n# s2\n# s3\n# s4\n# s5\nhelper() { echo old; }\n# c2\n'
on_main "main adds, and rewrites the helper" tests/mixed.test.sh '# top\n# case A\n# m1\n# s1\n# s2\n# s3\n# s4\n# s5\nhelper() { echo new; }\n'
run_factory --until implement
check "TC-011 the run stops with merge-conflict" stopped_merge_conflict
check "TC-011 the stop comment names the file and says a side changed existing test lines" changed_lines_names tests/mixed.test.sh
check "TC-011 the first block is not resolved: the file is the change's, nothing committed" \
  nothing_committed tests/mixed.test.sh '# top\n# case A\n# c1\n# s1\n# s2\n# s3\n# s4\n# s5\nhelper() { echo old; }\n# c2\n'
check "TC-011 the merge agent did not run" no_merge_agent

echo "two locked files that cannot be kept by both sides and one that could (TC-012)"
new_case
on_main "ancestor" tests/a.test.sh 'tests=(a b)\n' tests/b.test.sh '# head\nhelper() { echo old; }\n' tests/c.test.sh '# c\n'
past_red tests/a.test.sh 'tests=(a b c)\n' tests/b.test.sh '# head\nhelper() { echo old; }\n# case 158\n' tests/c.test.sh '# c\n# change c\n'
on_main "main moves" tests/a.test.sh 'tests=(a b d)\n' tests/b.test.sh '# head\nhelper() { echo new; }\n' tests/c.test.sh '# c\n# main c\n'
run_factory --until implement
check "TC-012 the run stops with merge-conflict" stopped_merge_conflict
check "TC-012 the stop comment names both files and says a side changed existing test lines" changed_lines_names tests/a.test.sh tests/b.test.sh
check "TC-012 that sentence does not name the file that could be kept by both sides" changed_lines_omits tests/c.test.sh
check "TC-012 nothing of the merge is committed" nothing_committed tests/c.test.sh '# c\n# change c\n'

echo "a test file deleted on the change and edited on main (TC-013)"
new_case
on_main "ancestor" tests/gone.test.sh '# one\n' tests/a.test.sh '# a\n'
past_red tests/gone.test.sh - tests/a.test.sh '# a\n# change a\n'
on_main "main edits it" tests/gone.test.sh '# one\n# two\n'
run_factory --until implement
check "TC-013 the run stops with merge-conflict" stopped_merge_conflict
check "TC-013 the stop comment names the file" stop_names tests/gone.test.sh
check "TC-013 nothing of the merge is committed" nothing_committed tests/a.test.sh '# a\n# change a\n'
check "TC-013 the merge agent did not run" no_merge_agent

echo "a locked test file added on both sides (TC-014)"
new_case
on_main "ancestor" src/keep.txt 'keep\n'
past_red tests/new.test.sh '# change case\n'
on_main "main adds the same file" tests/new.test.sh '# main case\n'
run_factory --until implement
check "TC-014 the run stops with merge-conflict" stopped_merge_conflict
check "TC-014 the stop comment names the file" stop_names tests/new.test.sh
check "TC-014 the file is not merged: it is the change's, nothing committed" nothing_committed tests/new.test.sh '# change case\n'
check "TC-014 the merge agent did not run" no_merge_agent

echo "a locked test file renamed on main and edited on the change; a binary locked file (TC-015)"
new_case
on_main "ancestor" tests/old.test.sh '# one\n# two\n# three\n# four\n# five\n'
past_red tests/old.test.sh '# one\n# two\n# three\n# four\n# five\n# change six\n'
# Renamed on main with similar content and a line appended at the same place as the change's: git detects the
# rename and records the common version, the change's and main's under the new path, a block of additions only.
on_main "main renames it" tests/old.test.sh - tests/renamed.test.sh '# one\n# two\n# three\n# four\n# five\n# main six\n'
renamed_conflict() { # the merge git makes here is a detected rename with all three versions under the new path
  local d; d=$(mktemp -d) || return 1
  git worktree add -q --detach "$d" "origin/$BR" >/dev/null 2>&1 || return 1
  git -C "$d" -c user.name=t -c user.email=t@t merge --no-commit main >/dev/null 2>&1
  local stages; stages=$(git -C "$d" ls-files -u -- tests/renamed.test.sh | awk '{print $3}' | sort -u | paste -sd' ')
  git -C "$d" merge --abort >/dev/null 2>&1; git worktree remove -f "$d" >/dev/null 2>&1
  [ "$stages" = "1 2 3" ]
}
check "TC-015 (a) rename: the set-up is a rename git detects (stages 1, 2 and 3 under the new path)" renamed_conflict
run_factory --until implement
check "TC-015 (a) rename: the run stops with merge-conflict" stopped_merge_conflict
check "TC-015 (a) rename: the stop comment names the file as it conflicts" stop_names tests/renamed.test.sh
check "TC-015 (a) rename: nothing of the merge is committed" nothing_committed tests/old.test.sh '# one\n# two\n# three\n# four\n# five\n# change six\n'
check "TC-015 (a) rename: the merge agent did not run" no_merge_agent
new_case
on_main "ancestor" tests/fixtures/data.bin 'a\0b\n'
past_red tests/fixtures/data.bin 'a\0b\nchange\n' tests/a.test.sh '# a\n'
on_main "main changes it" tests/fixtures/data.bin 'a\0b\nmain\n'
run_factory --until implement
check "TC-015 (b) binary: the run stops with merge-conflict" stopped_merge_conflict
check "TC-015 (b) binary: the stop comment names the file" stop_names tests/fixtures/data.bin
check "TC-015 (b) binary: nothing of the merge is committed" nothing_committed tests/a.test.sh '# a\n'
check "TC-015 (b) binary: the merge agent did not run" no_merge_agent

# ==== other files of the same merge ====
echo "additions in a locked test file and a conflict in CHANGELOG.md (TC-016)"
new_case
on_main "ancestor" tests/a.test.sh '# a\n' CHANGELOG.md '# Changelog\n\n- old\n'
past_red tests/a.test.sh '# a\n# change a\n' CHANGELOG.md '# Changelog\n\n- old\n- change entry\n'
on_main "main appends" tests/a.test.sh '# a\n# main a\n' CHANGELOG.md '# Changelog\n\n- old\n- main entry\n'
run_factory --until implement
M=$(merges | head -1)
check "TC-016 the merge agent ran once, with only CHANGELOG.md" test "$(merge_calls)" = CHANGELOG.md
check "TC-016 the test file holds the change's line then main's" file_is tests/a.test.sh '# a\n# change a\n# main a\n'
check "TC-016 CHANGELOG.md holds the merge agent's text" file_is CHANGELOG.md 'resolved by the merge agent\n'
check "TC-016 one merge commit holds both resolutions" bash -c '[ "$(git rev-list --merges "origin/$1" | wc -l)" = 1 ] &&
  [ "$(git show "$2:tests/a.test.sh")" = "$(printf "# a\n# change a\n# main a\n")" ] &&
  [ "$(git show "$2:CHANGELOG.md")" = "resolved by the merge agent" ]' _ "$BR" "${M:-none}"
check "TC-016 the run went on" went_on

echo "additions in a locked test file and a conflict in a sensitive file (TC-017)"
new_case
on_main "ancestor" tests/a.test.sh '# a\n' package.json '{"name": "x"}\n'
past_red tests/a.test.sh '# a\n# change a\n' package.json '{"name": "x", "a": 1}\n'
on_main "main moves" tests/a.test.sh '# a\n# main a\n' package.json '{"name": "x", "b": 2}\n'
run_factory --until implement
check "TC-017 the run stops with merge-conflict" stopped_merge_conflict
check "TC-017 nothing of the merge is committed" nothing_committed tests/a.test.sh '# a\n# change a\n'
check "TC-017 the merge agent did not run" no_merge_agent

echo "additions in a locked test file, and the merge agent leaves CHANGELOG.md unresolved (TC-018)"
for mode in mergemarkers mergenoop; do
  new_case
  on_main "ancestor" tests/a.test.sh '# a\n' CHANGELOG.md '# Changelog\n\n- old\n'
  past_red tests/a.test.sh '# a\n# change a\n' CHANGELOG.md '# Changelog\n\n- old\n- change entry\n'
  on_main "main appends" tests/a.test.sh '# a\n# main a\n' CHANGELOG.md '# Changelog\n\n- old\n- main entry\n'
  MODE=$mode
  run_factory --until implement
  what="markers left"; [ "$mode" = mergemarkers ] || what="the agent resolves nothing"
  check "TC-018 $what: the run stops with merge-conflict" stopped_merge_conflict
  check "TC-018 $what: nothing committed, the tree clean, no merge in progress" nothing_committed tests/a.test.sh '# a\n# change a\n'
done

# ==== where the rule applies ====
echo "the merge before the tests stage is unchanged (TC-019)"
new_case
on_main "ancestor" tests/a.test.sh '# a\n'
change_branch tests "state of #$I" tests/a.test.sh '# a\n# change a\n'
on_main "main appends" tests/a.test.sh '# a\n# main a\n'
run_factory --until tests
check "TC-019 the merge agent ran with the test file in its list" grep -qw 'tests/a.test.sh' <<<"$(merge_calls)"
check "TC-019 the log has no line about keeping both sides" log_never_kept_both
check "TC-019 the file is what the merge agent wrote" file_is tests/a.test.sh 'resolved by the merge agent\n'

echo "the conflict resolution every merge after the red commit calls (TC-020)"
# The merge stage of #108 does not exist yet; it will call the same function as sync_base. This case calls that
# function on a repository in a merge state, as that stage would.
echo "  note: the merge stage of #108 does not exist yet; the shared resolve_conflicts no-tests proves the rule for it"
new_case
on_main "ancestor" tests/a.test.sh '# a\n'
past_red tests/a.test.sh '# a\n# change a\n'
on_main "main appends" tests/a.test.sh '# a\n# main a\n'
G switch -q -C "$BR" "origin/$BR"
G merge --no-ff --no-commit main >/dev/null 2>&1 || true
UNIT_RC=0
( set +eu
  FACTORY_BIN=$R/.factory/core/bin
  # The files factory.sh sources, then its resolve_conflicts.
  eval "$(grep -E '^source "\$FACTORY_BIN/[A-Za-z0-9_-]+\.sh"' "$FACTORY_BIN/factory.sh")"
  load_config
  eval "$(awk '/^resolve_conflicts\(\) \{/,/^\}/' "$FACTORY_BIN/factory.sh")"
  # shellcheck disable=SC2034 # read by the factory's functions
  ISSUE=$I BRANCH=$BR CHANGE_DIR=$C STATE=$C/state.json LOG_DIR=$WORK/logs/unit-$I PROGRESS_STARTED="" FACTORY_PUSH=0 MAX_TURNS=1
  mkdir -p "$LOG_DIR"
  resolve_conflicts no-tests ) >"$WORK/unit-$I.log" 2>&1 || UNIT_RC=$?
[ -z "${BM_DEBUG:-}" ] || cat "$WORK/unit-$I.log" >&2 # BM_DEBUG=1: the function's log
unit_kept_both() { [ "$UNIT_RC" = 0 ] && [ "$(cat tests/a.test.sh)" = "$(printf '# a\n# change a\n# main a\n')" ]; }
check "TC-020 resolve_conflicts no-tests keeps both sides, the change's line first" unit_kept_both
check "TC-020 no agent ran" no_merge_agent
git merge --abort >/dev/null 2>&1 || true

echo "a test kept by both sides fails after the merge (TC-021)"
new_case
on_main "ancestor" tests/a.test.sh '# a\n'
past_red tests/a.test.sh '# a\n# change a\n'
# main's test passes only once the developer's second attempt has written src/cart.txt.
on_main "main adds a test" tests/a.test.sh '# a\n# main a\ngrep -q round2 src/cart.txt\n'
run_factory --until implement
check "TC-021 the failing test goes back to the developer: a second attempt runs" test "$(dev_calls)" = 2
check "TC-021 the run is not stopped with merge-conflict" no_merge_conflict_stop
check "TC-021 the second attempt passes and the run goes on" went_on

cd "$ROOT"
printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
