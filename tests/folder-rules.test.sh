#!/usr/bin/env bash
# Folder command rules (#103): `factory update` rewrites Bash(<prefix>/:*) into Bash(<prefix>/*) in
# .factory/config.sh and lists each rewrite; `factory doctor` warns about those left.
# Offline: the real `factory` of a temporary project, updated from a local release of this tree; `gh` is a stub.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

# ---- system boundaries: GitHub and Claude are stubs; the sandbox tools only need to exist ----
BIN=$WORK/bin; mkdir -p "$BIN"
printf '#!/bin/sh\nexit 1\n' >"$BIN/gh"
for t in claude bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; done
chmod +x "$BIN"/*
export PATH="$BIN:$PATH"

# ---- a local release v9.9.9 of this tree ----
REL=$WORK/rel; mkdir -p "$REL/releases/download/v9.9.9"
# The files of this tree as a release ships them: tracked or new, regular files only (a sandbox's placeholder devices
# and ignored evaluation results stay out).
V9=$WORK/v9; mkdir -p "$V9"
git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
  while IFS= read -r -d '' f; do [ ! -f "$ROOT/$f" ] || printf '%s\0' "$f"; done |
  tar -C "$ROOT" --null -T - -cf - | tar -C "$V9" -xf -
echo "9.9.9" >"$V9/core/VERSION"
printf '# Changelog\n\n## 9.9.9 — 2099-01-01\n\nA release.\n' >"$V9/CHANGELOG.md"
tar -czf "$REL/releases/download/v9.9.9/agent-factory-v9.9.9.tar.gz" -C "$WORK" --transform 's|^v9|agent-factory-v9.9.9|' v9
(cd "$REL/releases/download/v9.9.9" && sha256sum agent-factory-v9.9.9.tar.gz >SHA256SUMS)

# ---- a project with the factory installed, pushed to its origin ----
git init -q --bare "$WORK/origin.git"
BASE=$WORK/base; mkdir -p "$BASE"
git -C "$BASE" init -q -b main; printf '# Project\n' >"$BASE/README.md"
git -C "$BASE" add -A; git -C "$BASE" commit -q -m init
"$ROOT/install.sh" --from "$ROOT" --target "$BASE" >/dev/null
git -C "$BASE" add -A; git -C "$BASE" commit -q -m factory
git -C "$BASE" remote add origin "$WORK/origin.git"; git -C "$BASE" push -q origin main

# project <name> <config file>: a fresh copy of the project whose committed .factory/config.sh is <config file>;
# prints its path. An empty <config file> means no config.sh.
project() {
  local p=$WORK/$1
  cp -a "$BASE" "$p"
  if [ -n "$2" ]; then cp "$2" "$p/.factory/config.sh"; else rm -f "$p/.factory/config.sh"; fi
  git -C "$p" add -A; git -C "$p" commit -q -m config --allow-empty
  printf '%s\n' "$p"
}
commit_all() { git -C "$1" add -A; git -C "$1" commit -q -m step --allow-empty; }
# update <project> <log> [options]: the project's own `factory update` against the local release.
update() { local p=$1 log=$2; shift 2; (cd "$p" && .factory/core/bin/factory update --repo "file://$REL" --ref v9.9.9 "$@") >"$log" 2>&1 || true; }
# doctor <project> <log>: `factory doctor`; prints its exit status.
doctor() { local rc=0; (cd "$1" && .factory/core/bin/factory doctor) >"$2" 2>&1 || rc=$?; echo "$rc"; }
# count_is <n> <file> <text>: <text> appears on exactly <n> lines of <file>.
count_is() { [ "$(grep -cF -- "$3" "$2" || true)" = "$1" ]; }
# has_warn <log> <text>...: one warning line of the doctor holds every <text>.
has_warn() {
  local log=$1 line t; shift
  while IFS= read -r line; do
    [[ $line == "  warn  "* ]] || continue
    for t in "$@"; do [[ $line == *"$t"* ]] || continue 2; done
    return 0
  done <"$log"
  return 1
}
# no_rule_warning <log>: no warning of the doctor names a command rule.
no_rule_warning() { ! grep -E '^  warn  ' "$1" | grep -qF 'Bash('; }
# errors_of <log>: the error count of the doctor's summary line.
errors_of() { sed -n 's/^\([0-9]*\) error(s).*/\1/p' "$1" | tail -1; }
mode_of() { stat -c %a "$1"; }
C=$WORK/configs; mkdir -p "$C"

echo "factory update rewrites folder command rules"

cat >"$C/tc001" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(tests/run.sh)" "Bash(bash tests/:*)" "Bash(bash -n:*)")
project_tests() { :; }
EOF
cat >"$C/tc001.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(tests/run.sh)" "Bash(bash tests/*)" "Bash(bash -n:*)")
project_tests() { :; }
EOF
P=$(project tc001 "$C/tc001")
update "$P" "$WORK/tc001.log"
check "TC-001 the folder rule of FACTORY_CODE_COMMANDS is in working form, the rest of the file unchanged" cmp -s "$P/.factory/config.sh" "$C/tc001.want"
check "TC-001 the notice lists the rewrite once" count_is 1 "$WORK/tc001.log" 'Bash(bash tests/:*) → Bash(bash tests/*)'

cat >"$C/tc002" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_COMPONENTS=("api=api/" "web=web/")
component_api() {
  FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/:*)")
  project_tests() { :; }
}
component_web() {
  FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/:*)")
  project_tests() { :; }
}
EOF
cat >"$C/tc002.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_COMPONENTS=("api=api/" "web=web/")
component_api() {
  FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/*)")
  project_tests() { :; }
}
component_web() {
  FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/*)")
  project_tests() { :; }
}
EOF
P=$(project tc002 "$C/tc002")
update "$P" "$WORK/tc002.log"
check "TC-002 the folder rules inside component functions are in working form" cmp -s "$P/.factory/config.sh" "$C/tc002.want"
check "TC-002 the notice lists one rewrite per component" count_is 2 "$WORK/tc002.log" 'Bash(bash tools/tests/:*) → Bash(bash tools/tests/*)'

cat >"$C/tc003" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_VERIFY_COMMANDS=("Bash(bash tests/:*)")
project_tests() { :; }
EOF
cat >"$C/tc003.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_VERIFY_COMMANDS=("Bash(bash tests/*)")
project_tests() { :; }
EOF
P=$(project tc003 "$C/tc003")
update "$P" "$WORK/tc003.log"
check "TC-003 the folder rule of FACTORY_VERIFY_COMMANDS is in working form" cmp -s "$P/.factory/config.sh" "$C/tc003.want"

cat >"$C/tc004" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=(
  "Bash(tests/run.sh)"
    "Bash(bash tests/:*)"   # the suites
  'Bash(bash tools/:*)' # single-quoted
	"Bash(bash -n:*)"
)
# FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")
project_tests() { :; }
EOF
cat >"$C/tc004.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=(
  "Bash(tests/run.sh)"
    "Bash(bash tests/*)"   # the suites
  'Bash(bash tools/*)' # single-quoted
	"Bash(bash -n:*)"
)
# FACTORY_CODE_COMMANDS=("Bash(bash tests/*)")
project_tests() { :; }
EOF
P=$(project tc004 "$C/tc004")
update "$P" "$WORK/tc004.log"
check "TC-004 every folder rule of a multi-line array and of a commented-out line is in working form" cmp -s "$P/.factory/config.sh" "$C/tc004.want"
check "TC-004 the notice lists each rewrite of the double-quoted and commented rule" count_is 2 "$WORK/tc004.log" 'Bash(bash tests/:*) → Bash(bash tests/*)'
check "TC-004 the notice lists the rewrite of the single-quoted rule" count_is 1 "$WORK/tc004.log" 'Bash(bash tools/:*) → Bash(bash tools/*)'

cat >"$C/tc005" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tools/tests/:*)" "Bash(./scripts/:*)")
project_tests() { :; }
EOF
cat >"$C/tc005.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tools/tests/*)" "Bash(./scripts/*)")
project_tests() { :; }
EOF
P=$(project tc005 "$C/tc005")
update "$P" "$WORK/tc005.log"
check "TC-005 prefixes with several slashes and dots are rewritten" cmp -s "$P/.factory/config.sh" "$C/tc005.want"

printf 'FACTORY_BASE_BRANCH=main\r\n\tFACTORY_CODE_COMMANDS=("Bash(bash tests/:*)"  "Bash(bash -n:*)")   \r\nproject_tests() { :; }\t' >"$C/tc006"
printf 'FACTORY_BASE_BRANCH=main\r\n\tFACTORY_CODE_COMMANDS=("Bash(bash tests/*)"  "Bash(bash -n:*)")   \r\nproject_tests() { :; }\t' >"$C/tc006.want"
P=$(project tc006 "$C/tc006")
chmod 0640 "$P/.factory/config.sh"
update "$P" "$WORK/tc006.log"
check "TC-006 CRLF, tabs, trailing spaces and the missing final newline are kept byte for byte" cmp -s "$P/.factory/config.sh" "$C/tc006.want"
check "TC-006 the file mode is kept" test "$(mode_of "$P/.factory/config.sh")" = 640

cat >"$C/tc007" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(npm test:*)" "Bash(bash -n:*)" "Bash(cargo test:*)" "Bash(bash tests/*)" "Bash(bash tests/:*)" "Bash(:*)" "Bash(/:*)")
project_tests() { :; }
EOF
cat >"$C/tc007.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(npm test:*)" "Bash(bash -n:*)" "Bash(cargo test:*)" "Bash(bash tests/*)" "Bash(bash tests/*)" "Bash(:*)" "Bash(/:*)")
project_tests() { :; }
EOF
P=$(project tc007 "$C/tc007")
update "$P" "$WORK/tc007.log"
check "TC-007 only the folder rule changes; other rules and empty prefixes stay" cmp -s "$P/.factory/config.sh" "$C/tc007.want"
check "TC-007 the notice has exactly one rewrite line" count_is 1 "$WORK/tc007.log" '→'

cat >"$C/plain" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(cargo test:*)")
project_tests() { :; }
EOF
P=$(project tc008 "$C/plain")
update "$P" "$WORK/tc008.log"
check "TC-008 a config without folder rules is byte-identical after the update" cmp -s "$P/.factory/config.sh" "$C/plain"
check "TC-008 the printed notice says nothing about command rules" bash -c "! grep -qiE '→|command rule' '$WORK/tc008.log'"
commit_all "$P"
update "$P" "$WORK/tc008b.log" --summary "$WORK/tc008.md"
check "TC-008 the --summary file says nothing about command rules" bash -c "test -s '$WORK/tc008.md' && ! grep -qiE '→|command rule' '$WORK/tc008.md'"

P=$(project tc009 "")
update "$P" "$WORK/tc009dry.log" --dry-run
check "TC-009 without config.sh, a dry run leaves it absent" test ! -e "$P/.factory/config.sh"
update "$P" "$WORK/tc009.log"
check "TC-009 without config.sh, the update lists no rewrite" bash -c "! grep -qF '→' '$WORK/tc009.log' '$WORK/tc009dry.log'"
# The installer seeds an absent config.sh (as before this change); the rewrite never writes one of its own.
check "TC-009 without config.sh, the only config.sh afterwards is the unchanged seed" cmp -s "$P/.factory/config.sh" "$V9/templates/config.sh"

cat >"$C/tc010" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")
FACTORY_VERIFY_COMMANDS=("Bash(bash tests/:*)" "Bash(bash tools/tests/:*)")
project_tests() { :; }
EOF
P=$(project tc010 "$C/tc010")
update "$P" "$WORK/tc010.log" --summary "$WORK/tc010.md"
check "TC-010 the --summary file lists each occurrence of the first rule" count_is 2 "$WORK/tc010.md" 'Bash(bash tests/:*) → Bash(bash tests/*)'
check "TC-010 the --summary file lists the second rule" count_is 1 "$WORK/tc010.md" 'Bash(bash tools/tests/:*) → Bash(bash tools/tests/*)'
check "TC-010 the printed output lists each occurrence of the first rule" count_is 2 "$WORK/tc010.log" 'Bash(bash tests/:*) → Bash(bash tests/*)'
check "TC-010 the printed output lists the second rule" count_is 1 "$WORK/tc010.log" 'Bash(bash tools/tests/:*) → Bash(bash tools/tests/*)'

P=$WORK/tc001
cp "$P/.factory/config.sh" "$WORK/tc011.first"
commit_all "$P"
update "$P" "$WORK/tc011.log"
check "TC-011 a second update leaves the rewritten config byte-identical" cmp -s "$P/.factory/config.sh" "$WORK/tc011.first"
check "TC-011 a second update lists no rewrite" bash -c "! grep -qF '→' '$WORK/tc011.log'"

P=$(project tc013 "$C/tc001")
before=$(stat -c %y "$P/.factory/config.sh")
update "$P" "$WORK/tc013.log" --dry-run
check "TC-013 a dry run lists the rewrite it would make" count_is 1 "$WORK/tc013.log" 'Bash(bash tests/:*) → Bash(bash tests/*)'
check "TC-013 a dry run leaves the config byte-identical" cmp -s "$P/.factory/config.sh" "$C/tc001"
check "TC-013 a dry run leaves the config's mtime unchanged" test "$(stat -c %y "$P/.factory/config.sh")" = "$before"
check "TC-013 a dry run writes nothing in the repository" test -z "$(git -C "$P" status --porcelain --untracked-files=all)"

P=$(project tc014 "$C/plain")
update "$P" "$WORK/tc014.log" --dry-run
check "TC-014 a dry run without folder rules lists no rewrite" bash -c "! grep -qF '→' '$WORK/tc014.log'"

echo "factory doctor warns about folder command rules"

cat >"$C/tc015" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")
project_tests() { :; }
EOF
P=$(project tc015 "$C/tc015")
doctor "$P" "$WORK/tc015.log" >/dev/null
check "TC-015 a warning names FACTORY_CODE_COMMANDS, the rule and its working form" has_warn "$WORK/tc015.log" FACTORY_CODE_COMMANDS 'Bash(bash tests/:*)' 'Bash(bash tests/*)'

P=$(project tc016 "$C/tc003")
doctor "$P" "$WORK/tc016.log" >/dev/null
check "TC-016 a warning names FACTORY_VERIFY_COMMANDS, the rule and its working form" has_warn "$WORK/tc016.log" FACTORY_VERIFY_COMMANDS 'Bash(bash tests/:*)' 'Bash(bash tests/*)'

cat >"$C/tc017" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")
FACTORY_COMPONENTS=("api=api/" "web=web/")
component_api() {
  FACTORY_CODE_COMMANDS=("Bash(bash tools/tests/:*)")
  project_tests() { :; }
}
component_web() {
  FACTORY_CODE_COMMANDS=("Bash(bash tools/tests/:*)")
  project_tests() { :; }
}
EOF
P=$(project tc017 "$C/tc017")
mkdir -p "$P/api" "$P/web"
doctor "$P" "$WORK/tc017.log" >/dev/null
check "TC-017 the component's warning names api, the rule and its working form" has_warn "$WORK/tc017.log" api FACTORY_CODE_COMMANDS 'Bash(bash tools/tests/:*)' 'Bash(bash tools/tests/*)'
check "TC-017 a second component gets its own warning" has_warn "$WORK/tc017.log" web FACTORY_CODE_COMMANDS 'Bash(bash tools/tests/:*)' 'Bash(bash tools/tests/*)'
check "TC-017 the top-level rule gets a warning" has_warn "$WORK/tc017.log" FACTORY_CODE_COMMANDS 'Bash(bash tests/:*)' 'Bash(bash tests/*)'
check "TC-017 the top-level warning does not name a component" bash -c "! grep -E '^  warn  ' '$WORK/tc017.log' | grep -F 'Bash(bash tests/:*)' | grep -qwE 'api|web'"

P=$(project tc018-with "$C/tc015")
rc_with=$(doctor "$P" "$WORK/tc018-with.log")
P=$(project tc018-without "$C/plain")
rc_without=$(doctor "$P" "$WORK/tc018-without.log")
check "TC-018 a folder rule does not change the doctor's exit status" test "$rc_with" = "$rc_without"
check "TC-018 a folder rule is not counted as an error" test "$(errors_of "$WORK/tc018-with.log")" = "$(errors_of "$WORK/tc018-without.log")"
check "TC-018 a healthy project with a folder rule exits 0" test "$rc_with" = 0

cat >"$C/tc019" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(cargo test:*)" "Bash(bash -n:*)" "Bash(bash tests/*)")
project_tests() { :; }
EOF
P=$(project tc019 "$C/tc019")
doctor "$P" "$WORK/tc019.log" >/dev/null
check "TC-019 working forms and prefix rules give no folder-rule warning" no_rule_warning "$WORK/tc019.log"

P=$(project tc020 "$C/tc015")
update "$P" "$WORK/tc020-update.log"
doctor "$P" "$WORK/tc020.log" >/dev/null
check "TC-020 after the update, the doctor gives no folder-rule warning" no_rule_warning "$WORK/tc020.log"

cat >"$C/tc021" <<'EOF'
FACTORY_BASE_BRANCH=main
# FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")
FACTORY_COMPONENTS=("api=api/")
component_api() {
  FACTORY_CODE_COMMANDS=("Bash(cargo test:*)")
  project_tests() { :; }
}
component_old() {
  FACTORY_CODE_COMMANDS=("Bash(bash tools/tests/:*)")
  project_tests() { :; }
}
EOF
P=$(project tc021 "$C/tc021")
mkdir -p "$P/api"
doctor "$P" "$WORK/tc021.log" >/dev/null
check "TC-021 rules in a commented-out line or an undeclared component give no warning" no_rule_warning "$WORK/tc021.log"

echo "end to end"

cat >"$C/tc027" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")
FACTORY_COMPONENTS=("api=api/")
component_api() {
  FACTORY_CODE_COMMANDS=("Bash(cargo test:*)" "Bash(bash tools/tests/:*)")
  project_tests() { :; }
}
EOF
cat >"$C/tc027.want" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_CODE_COMMANDS=("Bash(bash tests/*)")
FACTORY_COMPONENTS=("api=api/")
component_api() {
  FACTORY_CODE_COMMANDS=("Bash(cargo test:*)" "Bash(bash tools/tests/*)")
  project_tests() { :; }
}
EOF
P=$(project tc027 "$C/tc027")
mkdir -p "$P/api"
rc_first=$(doctor "$P" "$WORK/tc027-doctor1.log")
check "TC-027 the doctor warns about both rules" test "$(grep -E '^  warn  ' "$WORK/tc027-doctor1.log" | grep -cF '/:*)')" = 2
update "$P" "$WORK/tc027-dry.log" --dry-run
check "TC-027 a dry run lists both rewrites" test "$(grep -cF '→' "$WORK/tc027-dry.log")" = 2
check "TC-027 a dry run leaves the config unchanged" cmp -s "$P/.factory/config.sh" "$C/tc027"
update "$P" "$WORK/tc027-update.log" --summary "$WORK/tc027.md"
check "TC-027 the update rewrites both rules" cmp -s "$P/.factory/config.sh" "$C/tc027.want"
check "TC-027 the summary lists both rewrites" bash -c "grep -qF 'Bash(bash tests/:*) → Bash(bash tests/*)' '$WORK/tc027.md' && grep -qF 'Bash(bash tools/tests/:*) → Bash(bash tools/tests/*)' '$WORK/tc027.md'"
rc_second=$(doctor "$P" "$WORK/tc027-doctor2.log")
check "TC-027 the doctor then gives no folder-rule warning" no_rule_warning "$WORK/tc027-doctor2.log"
check "TC-027 the doctor's exit status is the same as before the update" test "$rc_second" = "$rc_first"
commit_all "$P"
update "$P" "$WORK/tc027-again.log"
check "TC-027 a further update lists no rewrite" bash -c "! grep -qF '→' '$WORK/tc027-again.log'"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
