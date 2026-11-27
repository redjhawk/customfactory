#!/usr/bin/env bash
# Tests of install.sh: whatever the repository had before stays as it was, through install, update and uninstall.
# Offline: builds throw-away repositories and factory sources in a temporary folder.
set -euo pipefail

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
SRC=$WORK/v2; cp -r "$ROOT" "$SRC"; rm -rf "$SRC/.git"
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

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
