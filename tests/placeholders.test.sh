#!/usr/bin/env bash
# Sandbox placeholders (#64): the empty, read-only files Claude Code's sandbox leaves in the worktree never reach
# a commit or the checks. Offline: a throw-away repository with an origin, stub `gh` and `claude` for the repair.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'chmod -R u+w "$WORK" 2>/dev/null || true; rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; [ -z "${2:-}" ] || printf '       got: %s\n' "$2"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "$2"; fi; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
nope() { ! "$@"; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
# The configuration comes from the throw-away repository only, never from the environment of the runner.
unset -v FACTORY_HOME FACTORY_SENSITIVE_EXCEPT
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

# ph <path>...: what the sandbox leaves, an untracked regular file of 0 bytes and mode 444.
ph() { local p; for p in "$@"; do mkdir -p "$(dirname -- "$p")"; rm -f -- "$p"; : >"$p"; chmod 444 "$p"; done; }
# fresh <branch>: a clean worktree on a new branch from main.
fresh() {
  find . -path ./.git -prune -o -type d ! -perm -u+w -exec chmod u+w {} +
  git reset -q --hard; git clean -fdxq; G switch -q -c "$1" main
}
committed() { git show --name-only --format= HEAD | sort | tr '\n' ' '; }
absent() { local p; for p in "$@"; do [ ! -e "$p" ] && [ ! -L "$p" ] || return 1; done; }

git init -q --bare "$WORK/origin.git"
R=$WORK/repo; mkdir -p "$R/src"; cd "$R"
G init -q -b main; echo base >src/base.txt
G add -A; G commit -q -m init; G remote add origin "$WORK/origin.git"; G push -q origin main
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_PATHS=("src/**" "tests/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
FACTORY_SENSITIVE_PATTERN='(^|/)\.(env|npmrc)$'
FACTORY_SENSITIVE_EXCEPT=
FACTORY_REQUIRED_TOOLS=()
project_tests() { true; }
EOF
G add -A; G commit -q -m factory; G push -q origin main

FACTORY_BIN=$R/.factory/core/bin
# shellcheck source=../core/bin/lib.sh
source "$FACTORY_BIN/lib.sh"
load_config
# shellcheck source=../core/bin/gates.sh
source "$FACTORY_BIN/gates.sh"
# shellcheck disable=SC2034 # ISSUE is read by checkpoint
ISSUE=64

echo "placeholders are removed and never committed"
fresh tc-001
ph package.json .env .npmrc; echo hi >src/a.txt
drop_placeholders 2>/dev/null; checkpoint "stage" 2>/dev/null
eq "TC-001 the commit holds only the real change" "$(committed)" "src/a.txt "
check "TC-001 the placeholders are gone from the worktree" absent package.json .env .npmrc
eq "TC-001 the pushed branch holds no placeholder" \
  "$(git --git-dir="$WORK/origin.git" ls-tree -r --name-only tc-001 | grep -xE 'package\.json|\.env|\.npmrc' || true)" ""

fresh tc-002
ph sub/.bashrc a/b/yarn.lock sub/whatever.xyz; echo real >src/b.txt
drop_placeholders 2>/dev/null; checkpoint "stage" 2>/dev/null
check "TC-002 placeholders in subdirectories are gone, whatever their name" absent sub/.bashrc a/b/yarn.lock sub/whatever.xyz
eq "TC-002 and are not in the commit" "$(committed)" "src/b.txt "

echo "one log line per removed placeholder"
fresh tc-003
ph package.json sub/.bashrc
out=$(drop_placeholders 2>&1)
eq "TC-003 one line names package.json" "$(grep -c 'placeholder.* package\.json$' <<<"$out" || true)" 1
eq "TC-003 one line names sub/.bashrc" "$(grep -c 'placeholder.* sub/\.bashrc$' <<<"$out" || true)" 1
eq "TC-003 and no other line is about placeholders" "$(grep -c placeholder <<<"$out" || true)" 2

fresh tc-004
echo real >src/c.txt; echo changed >src/base.txt
out=$(drop_placeholders 2>&1)
eq "TC-004 without placeholders nothing is logged" "$out" ""
checkpoint "stage" 2>/dev/null
eq "TC-004 and the commit holds the same files as before" "$(committed)" "src/base.txt src/c.txt "

echo "the checks never see a placeholder"
fresh tc-005
ph package.json yarn.lock .npmrc
drop_placeholders 2>/dev/null
eq "TC-005 the changed paths are empty" "$(changed_paths)" ""
eq "TC-005 the changed files are empty" "$(changed_files)" ""
eq "TC-005 the change does not touch dependencies" "$(sensitive_files)" ""

fresh tc-006
ph .env .npmrc package.json tests/x.test.sh; echo real >src/a.txt
drop_placeholders 2>/dev/null
eq "TC-006 the sensitive-file check reports nothing" "$(sensitive_files)" ""
eq "TC-006 the paths outside documentation and tests are only the real change" "$(production_paths)" "src/a.txt"
eq "TC-006 no placeholder counts as a test file to lock" "$(test_files)" ""

echo "real files that look like placeholders are committed as before"
fresh tc-007
mkdir -p pkg; : >.gitkeep; : >pkg/__init__.py; chmod 644 .gitkeep pkg/__init__.py
drop_placeholders 2>/dev/null; checkpoint "stage" 2>/dev/null
check "TC-007 writable empty files stay" test -f .gitkeep -a -f pkg/__init__.py
eq "TC-007 and are committed" "$(committed)" ".gitkeep pkg/__init__.py "

fresh tc-008
printf x >ro.txt; printf x >package.json; chmod 444 ro.txt package.json
drop_placeholders 2>/dev/null; checkpoint "stage" 2>/dev/null
eq "TC-008 non-empty read-only files keep their content" "$(cat ro.txt package.json)" "xx"
eq "TC-008 and are committed" "$(committed)" "package.json ro.txt "

fresh tc-009
echo m >m.txt; echo e >e.txt; echo d >d.txt; G add -A; G commit -q -m tracked
echo m2 >m.txt; : >e.txt; chmod 444 e.txt; rm d.txt
drop_placeholders 2>/dev/null; checkpoint "stage" 2>/dev/null
eq "TC-009 tracked files are committed modified, emptied and deleted" \
  "$(git show --name-status --format= HEAD | tr '\t\n' ': ')" "D:d.txt M:e.txt M:m.txt "
check "TC-009 the emptied read-only tracked file stays" test -f e.txt

fresh tc-010
ph package.json; : >.gitkeep; chmod 644 .gitkeep; printf x >ro.txt; chmod 444 ro.txt
drop_placeholders 2>/dev/null; checkpoint "stage" 2>/dev/null
eq "TC-010 a mixed set commits the real files, not the placeholder" "$(committed)" ".gitkeep ro.txt "

echo "what is not a placeholder"
fresh tc-011
echo ignored.log >>.gitignore; G add -A; G commit -q -m ignore
ph ignored.log notignored.txt
drop_placeholders 2>/dev/null
check "TC-011 the not-ignored placeholder is removed" absent notignored.txt
check "TC-011 the ignored file is left alone" test -f ignored.log
checkpoint "stage" 2>/dev/null
check "TC-011 and is not committed" nope git cat-file -e HEAD:ignored.log

fresh tc-012
mkdir emptydir; chmod 555 emptydir
: >"$WORK/target"; chmod 444 "$WORK/target"; ln -s "$WORK/target" link
: >writable.txt; chmod 644 writable.txt
drop_placeholders 2>/dev/null
check "TC-012 an empty directory is untouched" test -d emptydir
check "TC-012 a symlink to an empty read-only file is untouched" test -L link
check "TC-012 an empty writable file is untouched" test -f writable.txt

echo "a placeholder that cannot be removed"
if [ "$(id -u)" = 0 ]; then
  echo "  skip TC-013, TC-014: root removes files from a read-only directory"
else
  fresh tc-013
  ph locked/package.json .env; chmod 555 locked; echo real >src/d.txt
  rc=0; out=$(drop_placeholders 2>&1) || rc=$?
  eq "TC-013 the run goes on" "$rc" 0
  check "TC-013 the log says locked/package.json could not be removed" grep -qE 'could not remove.* locked/package\.json$' <<<"$out"
  check "TC-013 a removable placeholder of the same run is still removed" absent .env
  eq "TC-013 the checks do not see it" "$(changed_paths)" "src/d.txt"
  checkpoint "stage" 2>/dev/null
  eq "TC-013 the real change is committed without it" "$(committed)" "src/d.txt "

  fresh tc-014
  ph locked/package.json; chmod 555 locked
  drop_placeholders 2>/dev/null
  eq "TC-014 an unremovable placeholder never marks the change as touching dependencies" "$(sensitive_files)" ""
fi

echo "a placeholder recreated by a later stage"
fresh tc-015
ph package.json; echo one >src/s1.txt
drop_placeholders 2>/dev/null; checkpoint "stage 1" 2>/dev/null
ph package.json; echo two >src/s2.txt
out=$(drop_placeholders 2>&1); checkpoint "stage 2" 2>/dev/null
eq "TC-015 the second stage commits only its real file" "$(committed)" "src/s2.txt "
check "TC-015 the recreated placeholder is gone again" absent package.json
eq "TC-015 with one new log line" "$(grep -c 'placeholder.* package\.json$' <<<"$out" || true)" 1

echo "a real file is never hidden"
fresh tc-018
printf x >.env; chmod 444 .env
drop_placeholders 2>/dev/null
eq "TC-018 a non-empty read-only .env is reported as sensitive" "$(sensitive_files)" ".env"

echo "the repair commits no placeholder"
STUBS=$WORK/stubs; mkdir -p "$STUBS"
cat >"$STUBS/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "api --paginate") echo '[{"user":{"login":"owner"},"body":"<!-- factory-supervisor {\"action\":\"repair\",\"reason\":\"gate\",\"progress\":\"tests/0\"} -->"}]' ;;
  "issue view") echo '{"number":5,"title":"t","body":"b","author":{"login":"owner"},"comments":[]}' ;;
  "run list") echo '[]' ;;
  "pr create") echo https://github.com/owner/repo/pull/3 ;;
  "issue comment") cat >/dev/null ;;
esac
exit 0
EOF
cat >"$STUBS/claude" <<'EOF'
#!/usr/bin/env bash
# Stub repair agent: a real fix, and the placeholders its sandbox leaves.
echo fixed >src/fix.txt
mkdir -p .factory-repair sub; echo "Result: fixed" >.factory-repair/summary.md
for p in package.json sub/.bashrc; do : >"$p"; chmod 444 "$p"; done
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$STUBS/gh" "$STUBS/claude"
R2=$WORK/repair; git clone -q -b main "$WORK/origin.git" "$R2"
(cd "$R2" && PATH="$STUBS:$PATH" FACTORY_LOG_DIR="$WORK/repair-logs" .factory/core/bin/repair.sh 5 >"$WORK/repair.log" 2>&1) || true
fix=$(git --git-dir="$WORK/origin.git" log --all --format= --name-only --grep='repair the stop of #5' | sed '/^$/d' | sort | tr '\n' ' ')
eq "TC-017 the repair commits its fix without the placeholders" "$fix" "src/fix.txt "
[ "$fix" = "src/fix.txt " ] || tail -5 "$WORK/repair.log"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
