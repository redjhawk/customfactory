#!/usr/bin/env bash
# Tests of install.sh: whatever the repository had before stays as it was, through install, update and uninstall.
# Offline: builds throw-away repositories and factory sources in a temporary folder.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
same() { cmp -s "$1" "$2"; }
quiet() { "$@" >"$WORK/last.log" 2>&1 || { cat "$WORK/last.log"; return 1; }; }

git_repo() { # a repository that already has skills, instructions and rules of its own
  local d=$1
  mkdir -p "$d/.agents/skills/team-style" "$d/.claude/skills/deploy" "$d/project-skills/go"
  printf -- '---\nname: team-style\ndescription: Our style.\n---\nUse tabs.\n' >"$d/.agents/skills/team-style/SKILL.md"
  printf -- '---\nname: deploy\ndescription: How we deploy.\n---\nNever on Fridays.\n' >"$d/.claude/skills/deploy/SKILL.md"
  printf 'Go rules.\n' >"$d/project-skills/go/SKILL.md"
  printf '# Our rules\n\nAlways write tests.\n' >"$d/AGENTS.md"
  printf '# Claude\n\nBe brief.\n' >"$d/CLAUDE.md"
  printf 'node_modules/\n' >"$d/.gitignore"
  git -C "$d" init -q -b main
  git -C "$d" add -A
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m init
  cp -r "$d" "$WORK/original"
}
commit_all() { git -C "$1" add -A; git -C "$1" -c user.name=t -c user.email=t@t commit -q -m "${2:-step}" --allow-empty; }
untouched() { # every file of the original repository is byte for byte the same, except the marked files
  local f
  while IFS= read -r f; do
    case $f in AGENTS.md|CLAUDE.md|.gitignore) continue ;; esac
    same "$WORK/original/$f" "$1/$f" || { echo "changed: $f"; return 1; }
  done < <(cd "$WORK/original" && git ls-files)
}
# source_copy <dir>: a copy of the factory's source, as a release ships it: no .git, no evaluation results (they
# reach gigabytes, and /tmp is often a small tmpfs), no placeholder devices of a sandbox: the tracked and new files.
source_copy() {
  mkdir -p "$1"
  git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do [ ! -f "$ROOT/$f" ] || printf '%s\0' "$f"; done |
    tar -C "$ROOT" --null -T - -cf - | tar -C "$1" -xf -
}
starts_with_original() { head -c "$(wc -c <"$WORK/original/$2")" "$1/$2" | cmp -s - "$WORK/original/$2"; }

echo "install"
R=$WORK/repo; git_repo "$R"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R" --with-github
check "every pre-existing skill and file is unchanged" untouched "$R"
check "AGENTS.md keeps its content and gains a block" starts_with_original "$R" AGENTS.md
check "AGENTS.md has the factory block" grep -q 'factory:begin' "$R/AGENTS.md"
check "CLAUDE.md keeps its content and imports AGENTS.md" bash -c "$(declare -f starts_with_original); WORK=$WORK; starts_with_original $R CLAUDE.md && grep -q '^@AGENTS.md' $R/CLAUDE.md"
check ".gitignore keeps its lines" grep -qx 'node_modules/' "$R/.gitignore"
check "factory skills go beside the project's" test -f "$R/.agents/skills/factory-request/SKILL.md" -a -f "$R/.claude/skills/factory-request/SKILL.md"
check "the config is seeded" test -f "$R/.factory/config.sh"
check "workflows installed with --with-github" test -f "$R/.github/workflows/factory.yml"
check "manifest written" grep -q $'^file\t.factory/core/bin/factory.sh\t' "$R/.factory/manifest.tsv"
check "licenses travel with the copies" test -f "$R/.factory/core/THIRD_PARTY_NOTICES.md" -a -f "$R/.agents/skills/factory-testing-rules/LICENSE.md"
commit_all "$R" install

echo "reinstall is idempotent"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R"
check "nothing changes on a second run" test -z "$(git -C "$R" status --porcelain)"

echo "a dirty working tree is refused"
echo x >>"$R/AGENTS.md"
check "refused" bash -c "! '$ROOT/install.sh' --from '$ROOT' --target '$R'"
git -C "$R" checkout -q AGENTS.md

echo "update over local edits"
SRC=$WORK/v2; source_copy "$SRC"
echo "0.2.0" >"$SRC/core/VERSION"
echo "new spec rule" >>"$SRC/core/prompts/spec.md"
echo "new tests rule" >>"$SRC/core/prompts/tests.md"
rm "$SRC/core/prompts/usecases.md" "$SRC/core/prompts/merge.md"
echo "new block line" >>"$SRC/templates/agents-block.md"
echo "my rule" >>"$R/.factory/core/prompts/spec.md"            # edited managed file
cp "$R/.factory/core/prompts/spec.md" "$WORK/spec.edited"
echo "FACTORY_DOCS=doc" >>"$R/.factory/config.sh"               # the project's own config
cp "$R/.factory/config.sh" "$WORK/config.edited"
echo "my merge rule" >>"$R/.factory/core/prompts/merge.md"      # edited, then dropped upstream
rm "$R/.github/workflows/factory-repair.yml"                     # a managed file the owner deleted
commit_all "$R" edits
quiet "$ROOT/install.sh" --from "$SRC" --target "$R"
check "an edited managed file is kept" same "$R/.factory/core/prompts/spec.md" "$WORK/spec.edited"
check "its new version is written beside it" grep -q 'new spec rule' "$R/.factory/core/prompts/spec.md.factory-new"
check "an unedited managed file is updated" grep -q 'new tests rule' "$R/.factory/core/prompts/tests.md"
check "config.sh is never touched" same "$R/.factory/config.sh" "$WORK/config.edited"
check "a file dropped upstream and never edited is removed" test ! -e "$R/.factory/core/prompts/usecases.md"
check "a file dropped upstream but edited is kept" grep -q 'my merge rule' "$R/.factory/core/prompts/merge.md"
check "a managed file the owner deleted stays deleted" test ! -e "$R/.github/workflows/factory-repair.yml"
check "workflows stay managed once installed" test -f "$R/.github/workflows/factory.yml"
check "an unedited block is updated" grep -q 'new block line' "$R/AGENTS.md"
check "every pre-existing skill and file is still unchanged" untouched "$R"
commit_all "$R" update

echo "an edited block is kept"
sed -i 's/^Feature work/Feature work (we edited this)/' "$R/AGENTS.md"
cp "$R/AGENTS.md" "$WORK/agents.edited"
commit_all "$R" edit-block
echo "newer block line" >>"$SRC/templates/agents-block.md"
quiet "$ROOT/install.sh" --from "$SRC" --target "$R"
check "AGENTS.md is left as edited" same "$R/AGENTS.md" "$WORK/agents.edited"
check "the new AGENTS.md is proposed beside it" grep -q 'newer block line' "$R/AGENTS.md.factory-new"
git -C "$R" checkout -q HEAD~1 -- AGENTS.md; rm -f "$R/AGENTS.md.factory-new" "$R"/.factory/core/prompts/*.factory-new
commit_all "$R" cleanup

echo "a file that existed before the factory is never overwritten"
R2=$WORK/repo2; rm -rf "$WORK/original"; git_repo "$R2"
mkdir -p "$R2/.agents/skills/factory-request"; echo "ours" >"$R2/.agents/skills/factory-request/SKILL.md"
commit_all "$R2" pre
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R2"
check "the existing file is kept" grep -qx ours "$R2/.agents/skills/factory-request/SKILL.md"
check "the factory's version is written beside it" test -f "$R2/.agents/skills/factory-request/SKILL.md.factory-new"
check "it is not recorded as managed" bash -c "! grep -q $'^file\t.agents/skills/factory-request/SKILL.md\t' '$R2/.factory/manifest.tsv'"

echo "dry run"
R3=$WORK/repo3; rm -rf "$WORK/original"; git_repo "$R3"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R3" --dry-run
check "a dry run writes nothing" test -z "$(git -C "$R3" status --porcelain --untracked-files=all)"

echo "CLAUDE.md that already imports AGENTS.md"
printf '@AGENTS.md\n' >"$R3/CLAUDE.md"; commit_all "$R3" claude
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R3"
check "gets no block" bash -c "! grep -q factory:begin '$R3/CLAUDE.md'"

echo "three-way merge of an edited managed file"
R4=$WORK/repo4; rm -rf "$WORK/original"; git_repo "$R4"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R4"; commit_all "$R4" install
f=.factory/core/prompts/implement.md
sed -i '1s/$/ (our wording)/' "$R4/$f"; commit_all "$R4" "edit the first line"
V3=$WORK/v3; source_copy "$V3"; echo "0.3.0" >"$V3/core/VERSION"
echo "- upstream rule at the end." >>"$V3/$(sed 's|^.factory/||' <<<"$f")"
quiet "$ROOT/install.sh" --from "$V3" --target "$R4"
check "a clean merge keeps the project's edit" grep -q '(our wording)' "$R4/$f"
check "and adds the factory's change" grep -q 'upstream rule at the end' "$R4/$f"
check "it is reported as merged" grep -q "merged .*$f" "$WORK/last.log"
check "no .factory-new is left" test ! -e "$R4/$f.factory-new"
check "the new upstream version is kept as the base of the next merge" cmp -s "$V3/core/prompts/implement.md" "$R4/.factory/base/$f"
commit_all "$R4" "update to 0.3"
V4=$WORK/v4; cp -r "$V3" "$V4"; echo "0.4.0" >"$V4/core/VERSION"; sed -i 's/^- upstream rule at the end\.$/- upstream rule, reworded./' "$V4/core/prompts/implement.md"
quiet "$ROOT/install.sh" --from "$V4" --target "$R4"
check "the next update merges again, from the kept base" bash -c "grep -q '(our wording)' '$R4/$f' && grep -q 'upstream rule, reworded' '$R4/$f' && ! grep -q 'at the end' '$R4/$f'"
commit_all "$R4" "update to 0.4"
sed -i '1s/(our wording)/(our second wording)/' "$R4/$f"; commit_all "$R4" "edit again"
V5=$WORK/v5; cp -r "$V4" "$V5"; echo "0.5.0" >"$V5/core/VERSION"; sed -i '1s/$/ (upstream wording)/' "$V5/core/prompts/implement.md"
cp "$R4/$f" "$WORK/edited.md"
quiet "$ROOT/install.sh" --from "$V5" --target "$R4"
check "a conflicting change leaves the project's file as it was" same "$R4/$f" "$WORK/edited.md"
check "and writes the merge with conflict markers beside it" bash -c "grep -q '^<<<<<<< $f (yours)' '$R4/$f.factory-new' && grep -q '(upstream wording)' '$R4/$f.factory-new'"
check "it is reported as a conflict" grep -q "conflict .*$f" "$WORK/last.log"

echo "factory update from a release"
REL=$WORK/rel; mkdir -p "$REL/releases/download/v9.9.9"
V9=$WORK/v9; source_copy "$V9"; echo "9.9.9" >"$V9/core/VERSION"
printf '# Changelog\n\n## 9.9.9 — 2099-01-01\n\n### Upgrade notes\n\n- Set FACTORY_NEW_THING.\n\n## 0.1.0 — 2026-11-27\n\nFirst.\n' >"$V9/CHANGELOG.md"
tar -czf "$REL/releases/download/v9.9.9/agent-factory-v9.9.9.tar.gz" -C "$WORK" --transform 's|^v9|agent-factory-v9.9.9|' v9
(cd "$REL/releases/download/v9.9.9" && sha256sum agent-factory-v9.9.9.tar.gz >SHA256SUMS)
R5=$WORK/repo5; rm -rf "$WORK/original"; git_repo "$R5"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R5" --with-github; commit_all "$R5" install
out=$(cd "$R5" && .factory/core/bin/factory update --check --repo "file://$REL" --ref v9.9.9)
check "--check says an update is available" grep -qx 'available v9.9.9' <<<"$out"
(cd "$R5" && quiet .factory/core/bin/factory update --repo "file://$REL" --ref v9.9.9 --summary "$WORK/summary.md")
check "the release's own installer updated the factory" grep -qx '# version 9.9.9' "$R5/.factory/manifest.tsv"
check "the manifest remembers where updates come from" grep -qx "# repo file://$REL" "$R5/.factory/manifest.tsv"
check "the upgrade notes are shown" grep -q 'Set FACTORY_NEW_THING' "$WORK/last.log"
check "the summary for the pull request has the versions and the notes" bash -c "grep -q 'to \*\*v9.9.9\*\*' '$WORK/summary.md' && grep -q 'FACTORY_NEW_THING' '$WORK/summary.md'"
check "the update workflow is installed with the others" test -f "$R5/.github/workflows/factory-update.yml"
# FACTORY_UPDATES=auto holds an update for a human on the summary's markers: keep them and the workflow in step.
check "a release's own upgrade notes are marked for the automatic update to hold" grep -q '^#### Upgrade notes' "$WORK/summary.md"
check "the update workflow holds on upgrade notes and on files to merge by hand" bash -c "grep -qF \"grep -q '^#### Upgrade notes'\" '$R5/.github/workflows/factory-update.yml' && grep -qF \"grep -q '^## To merge by hand'\" '$R5/.github/workflows/factory-update.yml'"
check "the update workflow opens a notice issue that its pull request closes" bash -c "grep -qF 'gh issue create --title \"\$title\" --label factory-update' '$R5/.github/workflows/factory-update.yml' && grep -qF 'Closes #' '$R5/.github/workflows/factory-update.yml'"
check "the update workflow merges only with FACTORY_UPDATES=auto" grep -qF "if: vars.FACTORY_UPDATES == 'auto'" "$R5/.github/workflows/factory-update.yml"
check "every pre-existing skill and file is still unchanged" untouched "$R5"
commit_all "$R5" update
out=$(cd "$R5" && .factory/core/bin/factory update --check --repo "file://$REL" --ref v9.9.9)
check "then it is up to date" grep -qx 'up-to-date v9.9.9' <<<"$out"

echo "an update from a project whose updater predates the rewrite of folder command rules"
R6=$WORK/repo6; rm -rf "$WORK/original"; git_repo "$R6"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R6"
cp "$ROOT/tests/fixtures/update-0.8.2.sh" "$R6/.factory/core/bin/update.sh" # the updater of 0.8.2, as installed then
sed -i 's/^# version .*/# version 0.8.2/' "$R6/.factory/manifest.tsv"
printf 'FACTORY_BASE_BRANCH=main\nFACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")\nproject_tests() { :; }\n' >"$R6/.factory/config.sh"
commit_all "$R6" "installed with 0.8.2"
(cd "$R6" && quiet .factory/core/bin/factory update --repo "file://$REL" --ref v9.9.9) || true
check "TC-012 one update run by the old updater rewrites the folder command rule" grep -qxF 'FACTORY_CODE_COMMANDS=("Bash(bash tests/*)")' "$R6/.factory/config.sh"
echo tampered >>"$REL/releases/download/v9.9.9/agent-factory-v9.9.9.tar.gz"
sed -i 's/^# version 9.9.9$/# version 0.1.0/' "$R5/.factory/manifest.tsv"; commit_all "$R5" "pretend old"
check "a release whose checksum does not match is refused" bash -c "cd '$R5' && ! .factory/core/bin/factory update --repo 'file://$REL' --ref v9.9.9 >/dev/null 2>&1"

echo "the update summary: upgrade notes and optional notes (#253)"
# A project at 1.6.0; each case publishes a release v1.8.0 with its own CHANGELOG.md and writes the summary of a dry run.
R7=$WORK/repo7; rm -rf "$WORK/original"; git_repo "$R7"
quiet "$ROOT/install.sh" --from "$ROOT" --target "$R7"
sed -i 's/^# version .*/# version 1.6.0/' "$R7/.factory/manifest.tsv"; commit_all "$R7" "installed 1.6.0"
V18=$WORK/v18; source_copy "$V18"; echo "1.8.0" >"$V18/core/VERSION"
# summary_of <case> <CHANGELOG.md text>: publishes v1.8.0 with that changelog, prints the path of the update's summary
summary_of() {
  local rel=$WORK/rel-$1
  mkdir -p "$rel/releases/download/v1.8.0"
  printf '%s\n' "$2" >"$V18/CHANGELOG.md"
  tar -czf "$rel/releases/download/v1.8.0/agent-factory-v1.8.0.tar.gz" -C "$WORK" --transform 's|^v18|agent-factory-v1.8.0|' v18
  (cd "$rel/releases/download/v1.8.0" && sha256sum agent-factory-v1.8.0.tar.gz >SHA256SUMS)
  (cd "$R7" && quiet .factory/core/bin/factory update --repo "file://$rel" --ref v1.8.0 --dry-run --summary "$WORK/summary-$1.md") >&2 || true
  echo "$WORK/summary-$1.md"
}
# heading_over <file> <text>: the nearest heading line above the first line holding the text
heading_over() { awk -v t="$2" '/^#/ {h = $0} index($0, t) {print h; exit}' "$1"; }
under() { [ "$(heading_over "$1" "$2")" = "$3" ]; } # under <file> <text> <heading>
# in_version <file> <version>: the lines of that version's part of the summary
in_version() { awk -v v="### $2 " 'index($0, v) == 1 {on = 1; next} on && /^###? / && !/^#### / {exit} on' "$1"; }
before() { # before <text> <first line> <second line>: in the text, the first line comes before the second
  local a b
  a=$(grep -nxF -- "$2" <<<"$1" | head -1 | cut -d: -f1)
  b=$(grep -nxF -- "$3" <<<"$1" | head -1 | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
no_line() { ! grep -qE -- "$2" "$1"; } # no_line <file> <regex>

CL_BOTH=$(cat <<'EOF'
# Changelog

## 1.8.0 — 2027-01-03

### Optional notes

- O2 is worth a try.

### Changes

- Third change.

## 1.7.0 — 2027-01-02

### Upgrade notes

- U1 must be granted.

### Optional notes

- O1 may be set.

### Changes

- Second change.

## 1.6.0 — 2027-01-01

### Upgrade notes

- U0 of the installed version.

### Changes

- First change.
EOF
)
S=$(summary_of both "$CL_BOTH")
check "TC-009 the upgrade note U1 of 1.7.0 is under an 'Upgrade notes' heading" under "$S" 'U1 must be granted.' '#### Upgrade notes'
check "TC-009 the optional notes O1 of 1.7.0 and O2 of 1.8.0 are each under an 'Optional notes' heading" \
  bash -c "$(declare -f heading_over under); under '$S' 'O1 may be set.' '#### Optional notes' && under '$S' 'O2 is worth a try.' '#### Optional notes'"
check "TC-009 in the part of 1.7.0, the Upgrade notes heading comes before the Optional notes heading" \
  before "$(in_version "$S" 1.7.0)" '#### Upgrade notes' '#### Optional notes'
check "TC-009 the notes of the installed 1.6.0 are not in the summary" no_line "$S" 'U0 of the installed version'

CL_OPT=$(cat <<'EOF'
# Changelog

## 1.8.0 — 2027-01-03

### Optional notes

- Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.

### Changes

- Third change.

## 1.7.0 — 2027-01-02

### Optional notes

- O1 may be set.

### Changes

- Second change.
EOF
)
S=$(summary_of opt "$CL_OPT")
check "TC-010 with only optional notes, the summary has an Optional notes heading" grep -qx '#### Optional notes' "$S"
check "TC-010 with only optional notes, the summary has no Upgrade notes heading" no_line "$S" '^#+ +Upgrade notes'
CL_UP=$(cat <<'EOF'
# Changelog

## 1.8.0 — 2027-01-03

### Upgrade notes

- Give `FACTORY_TOKEN` the Actions permission.

### Changes

- Third change.
EOF
)
S=$(summary_of up "$CL_UP")
check "TC-010 with only upgrade notes, the summary has an Upgrade notes heading" grep -qx '#### Upgrade notes' "$S"
check "TC-010 with only upgrade notes, the summary has no Optional notes heading" no_line "$S" '^#+ +Optional notes'
CL_NONE=$(cat <<'EOF'
# Changelog

## 1.8.0 — 2027-01-03

### Changes

- Third change.

## 1.7.0 — 2027-01-02

### Changes

- Second change.
EOF
)
S=$(summary_of none "$CL_NONE")
check "TC-010 with no notes, the summary has neither an Upgrade notes nor an Optional notes heading" no_line "$S" '^#+ +(Upgrade|Optional) notes'
check "TC-010 with no notes, the summary still lists the versions" bash -c "grep -q 'Third change.' '$S' && grep -q 'Second change.' '$S'"

CL_PUBLISHED=$(cat <<'EOF'
# Changelog

## 1.8.0 — 2027-01-03

### Upgrade notes

- Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.

### Changes

- Third change.
EOF
)
S=$(summary_of published "$CL_PUBLISHED")
# shellcheck disable=SC2016 # the backticks are Markdown
check "TC-014 a published Upgrade notes section of optional advice stays under the 'Upgrade notes' heading the update holds on" \
  under "$S" 'Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.' '#### Upgrade notes'

echo "uninstall"
quiet "$ROOT/install.sh" --target "$R" --uninstall
check "core files are removed" test ! -e "$R/.factory/core/bin/factory.sh"
check "an edited managed file is kept" test -f "$R/.factory/core/prompts/spec.md"
check "config.sh and local/ are kept" test -f "$R/.factory/config.sh" -a -f "$R/.factory/local/README.md"
check "factory skills are removed" test ! -e "$R/.agents/skills/factory-request/SKILL.md"
check "the project's skills are untouched" bash -c "grep -q 'Use tabs' '$R/.agents/skills/team-style/SKILL.md' && grep -q Fridays '$R/.claude/skills/deploy/SKILL.md' && test -f '$R/project-skills/go/SKILL.md'"
check "AGENTS.md is back to its original content" bash -c "git -C '$R' show \$(git -C '$R' rev-list --max-parents=0 HEAD):AGENTS.md | cmp -s - '$R/AGENTS.md'"
check "CLAUDE.md is back to its original content" bash -c "git -C '$R' show \$(git -C '$R' rev-list --max-parents=0 HEAD):CLAUDE.md | cmp -s - '$R/CLAUDE.md'"
check ".gitignore is back to its original content" bash -c "git -C '$R' show \$(git -C '$R' rev-list --max-parents=0 HEAD):.gitignore | cmp -s - '$R/.gitignore'"

# ---- the installer creates the priority labels of requests (#93, FR-REQPREP-009) ----
# The catalogue of #93 numbers its cases from TC-001: each name here starts with "#93".
# GitHub is the system boundary: a stub gh keeps the repository's labels in $GHSTUB/labels (name, colour,
# description, tab-separated) and records every call in $GHSTUB/calls. $GHSTUB/unauth makes it unauthenticated;
# $GHSTUB/refuse lists the labels whose creation it refuses. It reaches a repository only through a github.com remote.
echo "priority labels (#93)"
GHSTUB=$WORK/ghstub; STUBBIN=$WORK/stubbin; export GHSTUB; mkdir -p "$STUBBIN"
cat >"$STUBBIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHSTUB/calls"
touch "$GHSTUB/labels"
reach() { [ ! -e "$GHSTUB/unauth" ] && git remote -v 2>/dev/null | grep -q 'github\.com'; }
case "$1 $2" in
  "auth status") [ ! -e "$GHSTUB/unauth" ] ;;
  "repo view") reach && echo "owner/project PUBLIC" ;;
  "label list") reach && cut -f1 "$GHSTUB/labels" ;;
  "label create")
    reach || exit 1
    name=$3 color="" desc="" force=0; shift 3
    while [ $# -gt 0 ]; do case $1 in --color|-c) color=$2; shift ;; --description|-d) desc=$2; shift ;; --force|-f) force=1 ;; esac; shift; done
    ! grep -qxF -- "$name" "$GHSTUB/refuse" 2>/dev/null || { echo "HTTP 403: refused" >&2; exit 1; }
    if cut -f1 "$GHSTUB/labels" | grep -qxF -- "$name"; then
      [ "$force" = 1 ] || { echo "label with name \"$name\" already exists; use \`--force\` to update its color and description" >&2; exit 1; }
      awk -F'\t' -v n="$name" '$1 != n' "$GHSTUB/labels" >"$GHSTUB/labels.new"; mv "$GHSTUB/labels.new" "$GHSTUB/labels"
    fi
    printf '%s\t%s\t%s\n' "$name" "$color" "$desc" >>"$GHSTUB/labels" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$STUBBIN/gh"
# A PATH without any gh: every other command of PATH, linked into one folder.
NOGH=$WORK/nogh; mkdir -p "$NOGH"
IFS=: read -ra path_dirs <<<"$PATH"
for d in "${path_dirs[@]}"; do
  for f in "$d"/*; do n=${f##*/}; [ "$n" = gh ] || [ ! -x "$f" ] || [ -e "$NOGH/$n" ] || ln -s "$f" "$NOGH/$n"; done
done
gh_reset() { rm -rf "$GHSTUB"; mkdir -p "$GHSTUB"; : >"$GHSTUB/labels"; : >"$GHSTUB/calls"; }
stored() { cut -f1 "$GHSTUB/labels" | sort | tr '\n' ' ' | sed 's/ $//'; } # the labels of the repository
creates() { grep -c '^gh label create ' "$GHSTUB/calls" || true; }
FOUR="priority:could priority:must priority:should priority:wont"
new_project() { # new_project <dir> [github]: an empty project, committed; with "github", a GitHub remote
  mkdir -p "$1"; git -C "$1" init -q -b main; printf '# Project\n' >"$1/README.md"; commit_all "$1" init
  [ "${2:-}" != github ] || git -C "$1" remote add github https://github.com/owner/project.git
}
# install_with <project> <PATH>: the installer from another folder, with that PATH; sets OUT and RC.
install_with() { RC=0; OUT=$(cd "$WORK" && PATH=$2 "$ROOT/install.sh" --from "$ROOT" --target "$1" 2>&1) || RC=$?; }
notes() { grep -i 'priority label' <<<"$OUT" | grep -i 'not created' || true; } # the installer's note lines
one_note() { [ "$(notes | grep -c .)" = 1 ] && notes | grep -q 'factory doctor'; }
installed() { [ "$RC" = 0 ] && [ -f "$1/.factory/core/bin/factory.sh" ] && [ -f "$1/.agents/skills/factory-request/SKILL.md" ]; }

P=$WORK/labels-new; new_project "$P" github; gh_reset
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-014 the installer exits 0" test "$RC" = 0
check "#93 TC-014 the four priority labels exist on the project's repository" test "$(stored)" = "$FOUR"
check "#93 TC-014 a successful installation prints no note about the priority labels" test -z "$(notes)"
commit_all "$P" install; : >"$GHSTUB/calls"
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-014 a rerun of the installer creates no label" test "$(creates)" = 0
check "#93 TC-014 a rerun leaves each priority label once" test "$(stored)" = "$FOUR"

P=$WORK/labels-existing; new_project "$P" github; gh_reset
printf 'priority:should\t00ff00\tOurs\n' >"$GHSTUB/labels"
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-015 the three missing priority labels are created" test "$(creates)" = 3
check "#93 TC-015 the four priority labels exist" test "$(stored)" = "$FOUR"
check "#93 TC-015 priority:should keeps its colour and description" grep -qxF $'priority:should\t00ff00\tOurs' "$GHSTUB/labels"

P=$WORK/labels-nogh; new_project "$P" github; gh_reset
install_with "$P" "$NOGH"
check "#93 TC-016 (a) without gh, the installer exits 0 and installs its files" installed "$P"
check "#93 TC-016 (a) without gh, one line says the priority labels were not created and factory doctor creates them" one_note
P=$WORK/labels-unauth; new_project "$P" github; gh_reset; touch "$GHSTUB/unauth"
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-016 (b) with gh not authenticated, the installer exits 0 and installs its files" installed "$P"
check "#93 TC-016 (b) with gh not authenticated, one line says the priority labels were not created and factory doctor creates them" one_note
check "#93 TC-016 (b) with gh not authenticated, no label is created" test -z "$(stored)"
P=$WORK/labels-noremote; new_project "$P"; gh_reset
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-016 (c) without a GitHub remote, the installer exits 0 and installs its files" installed "$P"
check "#93 TC-016 (c) without a GitHub remote, one line says the priority labels were not created and factory doctor creates them" one_note
P=$WORK/labels-refused; new_project "$P" github; gh_reset; echo 'priority:could' >"$GHSTUB/refuse"
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-016 (d) with a refused label, the installer exits 0 and installs its files" installed "$P"
check "#93 TC-016 (d) with a refused label, one line says the priority labels were not created and factory doctor creates them" one_note

# The whole preparation of a project: install, then factory doctor, then the skill the owner runs.
P=$WORK/labels-e2e; new_project "$P" github; gh_reset
install_with "$P" "$STUBBIN:$PATH"
check "#93 TC-023 the installer creates the four priority labels" test "$(stored)" = "$FOUR"
commit_all "$P" install; : >"$GHSTUB/calls"
doctor_out=$(cd "$P" && PATH="$STUBBIN:$PATH" .factory/core/bin/factory doctor 2>&1) || true
present() { local l; for l in must should could wont; do grep -E '^  ok ' <<<"$doctor_out" | grep -F "label priority:$l" | grep -qF exists || return 1; done; }
check "#93 TC-023 factory doctor then reports the four priority labels present" present
check "#93 TC-023 factory doctor creates no label" test "$(creates)" = 0
skill=$P/.agents/skills/factory-request/SKILL.md
check "#93 TC-023 the installed /factory-request asks the priority, must to wont" bash -c "awk -v RS= '{gsub(/\n/, \" \"); print}' '$skill' | grep -i priority | grep -w must | grep -w should | grep -w could | grep -qw wont"
check "#93 TC-023 the installed /factory-request never mentions ai-dev" bash -c "! grep -q ai-dev '$skill'"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
