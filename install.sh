#!/usr/bin/env bash
# Installer of the agent factory. Installs, updates and uninstalls without ever losing anything that was there.
#
#   install.sh [--target DIR] [--from DIR | --ref TAG [--repo URL] [--sha256 HASH]] [--with-github]
#              [--skills-dirs "DIR ..."] [--dry-run] [--allow-dirty] [--uninstall]
#
# Rules it keeps, on every run:
#   - It writes only the files of its manifest (.factory/manifest.tsv) and the marked blocks it owns in AGENTS.md,
#     CLAUDE.md and .gitignore. Every other file, skill and rule of the repository stays exactly as it was.
#   - A file it installed and you edited is kept as you left it; the new version goes next to it as
#     <file>.factory-new, for you to merge. Same for a marked block you edited, and for a file that already
#     existed where it wants to write.
#   - It removes a file only when the file is in its manifest, the new version no longer ships it, and you never
#     edited it. A managed file you deleted stays deleted.
#   - It never runs `rm -r` in the repository, never replaces a folder with a link, never deletes outside its manifest.
#   - The seeds (.factory/config.sh, .factory/local/) are created once and then belong to you: never touched again,
#     except that a command rule Bash(<prefix>/:*) in config.sh, which matches nothing, is rewritten Bash(<prefix>/*).
#   - Non-interactive, offline with --from, idempotent. --dry-run prints the plan and writes nothing.
set -euo pipefail

VERSION_FILE=core/VERSION
BEGIN_MD='<!-- factory:begin (managed by the agent factory installer; edit outside this block) -->'
END_MD='<!-- factory:end -->'
BEGIN_SH='# factory:begin (managed by the agent factory installer; edit outside this block)'
END_SH='# factory:end'

TARGET="" FROM="" REF="" REPO_URL=${FACTORY_REPO_URL:-} SHA="" WITH_GITHUB="" DRY=0 DIRTY=0 UNINSTALL=0
SKILLS_DIRS=".agents/skills .claude/skills"
usage() { sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
while [ $# -gt 0 ]; do
  case $1 in
    --target) TARGET=$2; shift ;;
    --from) FROM=$2; shift ;;
    --ref) REF=$2; shift ;;
    --repo) REPO_URL=$2; shift ;;
    --sha256) SHA=$2; shift ;;
    --with-github) WITH_GITHUB=1 ;;
    --skills-dirs) SKILLS_DIRS=$2; shift ;;
    --dry-run) DRY=1 ;;
    --allow-dirty) DIRTY=1 ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) usage ;;
    *) echo "unknown option $1" >&2; usage ;;
  esac
  shift
done

say() { printf '%s\n' "$*"; }
fail() { printf 'install.sh: %s\n' "$*" >&2; exit 1; }
if command -v sha256sum >/dev/null; then sha() { sha256sum | cut -d' ' -f1; }
elif command -v shasum >/dev/null; then sha() { shasum -a 256 | cut -d' ' -f1; }
else fail "sha256sum or shasum is required"; fi
file_sha() { sha <"$1"; }

# ---- source ----

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
SOURCE_DESC=""
if [ -z "$FROM" ] && [ -z "$REF" ] && [ -f "$(dirname -- "$0")/$VERSION_FILE" ]; then FROM=$(dirname -- "$0"); fi
if [ -n "$FROM" ]; then
  FROM=$(cd -- "$FROM" && pwd)
  [ -f "$FROM/$VERSION_FILE" ] || fail "$FROM is not an agent factory checkout (no $VERSION_FILE)"
  SOURCE_DESC="$FROM@$(git -C "$FROM" describe --tags --always --dirty 2>/dev/null || echo unversioned)"
  # factory update runs a downloaded release's installer with --from; --repo and --ref then say where it came from.
  [ -z "$REPO_URL" ] || [ -z "$REF" ] || SOURCE_DESC="$REPO_URL@$REF"
elif [ "$UNINSTALL" = 0 ]; then
  [ -n "$REF" ] || fail "give --from <checkout> or --ref <tag>"
  [ -n "$REPO_URL" ] || fail "--ref needs --repo <https://github.com/owner/repo> (or FACTORY_REPO_URL)"
  command -v curl >/dev/null || fail "curl is required to download $REF"
  # A release publishes agent-factory-<tag>.tar.gz and its SHA256SUMS: download both and check one against the
  # other. Any other ref (a commit, a branch) is GitHub's source archive, checked only against --sha256.
  asset="agent-factory-$REF.tar.gz"
  if curl -fsSL "${REPO_URL%/}/releases/download/$REF/$asset" -o "$TMP/src.tar.gz" 2>/dev/null; then
    curl -fsSL "${REPO_URL%/}/releases/download/$REF/SHA256SUMS" -o "$TMP/SHA256SUMS" || fail "release $REF has no SHA256SUMS"
    listed=$(awk -v f="$asset" '$2 == f || $2 == "*" f {print $1}' "$TMP/SHA256SUMS")
    [ -n "$listed" ] || fail "SHA256SUMS of $REF does not list $asset"
    [ "$(file_sha "$TMP/src.tar.gz")" = "$listed" ] || fail "checksum mismatch for $asset: SHA256SUMS says $listed"
  else
    curl -fsSL "${REPO_URL%/}/archive/$REF.tar.gz" -o "$TMP/src.tar.gz" || fail "could not download $REF from $REPO_URL"
    [ -n "$SHA" ] || say "note: $REF is not a release; no --sha256 given, so its archive is not checked (sha256 $(file_sha "$TMP/src.tar.gz"))"
  fi
  got=$(file_sha "$TMP/src.tar.gz")
  [ -z "$SHA" ] || [ "$got" = "$SHA" ] || fail "checksum mismatch for $REF: expected $SHA, got $got"
  mkdir "$TMP/src"; tar -xzf "$TMP/src.tar.gz" -C "$TMP/src" --strip-components=1
  FROM="$TMP/src"; SOURCE_DESC="$REPO_URL@$REF"
fi

# ---- target ----

TARGET=${TARGET:-$PWD}
TARGET=$(cd -- "$TARGET" && pwd)
if git -C "$TARGET" rev-parse --show-toplevel >/dev/null 2>&1; then
  TARGET=$(git -C "$TARGET" rev-parse --show-toplevel)
  if [ "$DRY" = 0 ] && [ "$DIRTY" = 0 ] && [ -n "$(git -C "$TARGET" status --porcelain)" ]; then
    fail "the working tree of $TARGET has uncommitted changes: commit them first, so that everything this installer does shows as one reviewable diff (or pass --allow-dirty)"
  fi
else
  say "note: $TARGET is not a git repository; nothing will be lost, but changes are easier to review in one"
fi
cd "$TARGET"
MANIFEST=.factory/manifest.tsv
NEW_MANIFEST="$TMP/manifest.tsv"
: >"$NEW_MANIFEST"

# old_hash <kind> <path>: the hash the manifest recorded, or nothing.
old_hash() { [ -f "$MANIFEST" ] && awk -F'\t' -v k="$1" -v p="$2" '$1 == k && $2 == p {print $3; exit}' "$MANIFEST" || true; }
record() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$NEW_MANIFEST"; }

declare -a REPORT=()
note() { REPORT+=("$1"$'\t'"$2"); }

do_write() { # do_write <src> <dst>
  [ "$DRY" = 1 ] && return 0
  mkdir -p "$(dirname -- "$2")"
  cp "$1" "$2.factory-tmp" && mv "$2.factory-tmp" "$2"
  if [ -x "$1" ]; then chmod +x "$2"; fi
}
do_side() { # do_side <src> <dst>: the new version next to a file the installer must not overwrite
  [ "$DRY" = 1 ] && return 0
  cp "$1" "$2.factory-new"
}

# base_of <dst> <hash> <out>: the content the installer installed at <dst> (its sha256 is <hash>), for a three-way
# merge: the copy in .factory/base/ (kept after an earlier merge), else the revision of <dst> in this repository's
# history with that content (the commit of the installation). Fails when neither has it.
BASE_DIR=.factory/base
base_of() {
  local dst=$1 hash=$2 out=$3 rev
  if [ -f "$BASE_DIR/$dst" ] && [ "$(file_sha "$BASE_DIR/$dst")" = "$hash" ]; then cp "$BASE_DIR/$dst" "$out"; return 0; fi
  git rev-parse --git-dir >/dev/null 2>&1 || return 1
  for rev in $(git log --format=%H -n 100 -- "$dst" 2>/dev/null); do
    git show "$rev:$dst" >"$out" 2>/dev/null || continue
    [ "$(file_sha "$out")" = "$hash" ] && return 0
  done
  return 1
}

# merge_edited <src> <dst> <installed hash>: dst was edited after the installer wrote it. With the installed
# version as base, a three-way merge keeps the edits and adds what changed upstream. A clean merge is written to
# dst; the new upstream version becomes the base of the next merge (.factory/base/). A conflicting one leaves dst
# as it is and writes the merge, with conflict markers, beside it. Without a base: the new version beside it.
merge_edited() {
  local src=$1 dst=$2 old=$3 rc=0
  if ! command -v git >/dev/null || ! base_of "$dst" "$old" "$TMP/base"; then
    do_side "$src" "$dst"; note modified "$dst (edited locally: kept; new version in $dst.factory-new)"; record file "$dst" "$old"; return
  fi
  git merge-file -p -L "$dst (yours)" -L "$dst (installed)" -L "$dst (factory $VERSION)" "$dst" "$TMP/base" "$src" >"$TMP/merged" 2>/dev/null || rc=$?
  if [ "$rc" = 0 ]; then
    do_write "$TMP/merged" "$dst"; [ ! -x "$src" ] || [ "$DRY" = 1 ] || chmod +x "$dst"
    do_write "$src" "$BASE_DIR/$dst"
    note merged "$dst (your edits kept, the factory's changes added)"; record file "$dst" "$(file_sha "$src")"; record base "$BASE_DIR/$dst" "$(file_sha "$src")"
    [ "$DRY" = 1 ] || rm -f -- "$dst.factory-new"
  else
    do_side "$TMP/merged" "$dst"
    [ -f "$BASE_DIR/$dst" ] || do_write "$TMP/base" "$BASE_DIR/$dst"
    note conflict "$dst (edited locally and changed upstream: kept; the merge, with conflict markers, in $dst.factory-new)"
    record file "$dst" "$old"; record base "$BASE_DIR/$dst" "$old"
  fi
}

# install_file <src> <dst>: the decision table of a managed file.
install_file() {
  local src=$1 dst=$2 new old cur
  new=$(file_sha "$src"); old=$(old_hash file "$dst")
  if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
    if [ "$old" = - ] || [ -n "$old" ]; then
      note kept-deleted "$dst"; record file "$dst" -; return   # you deleted it: it stays deleted
    fi
    do_write "$src" "$dst"; note added "$dst"; record file "$dst" "$new"; return
  fi
  if [ -L "$dst" ] || [ -d "$dst" ]; then
    note conflict "$dst (a link or a folder is there; left alone)"; return
  fi
  cur=$(file_sha "$dst")
  if [ "$cur" = "$new" ]; then
    record file "$dst" "$new"; [ -n "$old" ] && note unchanged "$dst" || note adopted "$dst"
  elif [ -z "$old" ]; then
    do_side "$src" "$dst"; note conflict "$dst (it existed before the factory: kept; new version in $dst.factory-new)"
  elif [ "$cur" = "$old" ]; then
    do_write "$src" "$dst"; note updated "$dst"; record file "$dst" "$new"
    [ "$DRY" = 1 ] || rm -f -- "$dst.factory-new"
  else
    merge_edited "$src" "$dst" "$old"
  fi
}

# seed_file <src> <dst>: created once, then the project's own.
seed_file() {
  if [ -e "$1" ] && [ ! -e "$2" ]; then
    do_write "$1" "$2"; note seeded "$2"
  fi
  if [ -e "$2" ] || [ "$DRY" = 1 ]; then record seed "$2" ""; fi
}

# fix_folder_rules <config>: rewrites each Claude Code rule Bash(<prefix>/:*), which matches no command under the
# folder, into its working form Bash(<prefix>/*). Every other byte and the file mode stay; each rewrite is noted.
fix_folder_rules() {
  local LC_ALL=C file=$1 content="" out="" rest found re='Bash\(([^()]+/):\*\)'
  local -a fixed=()
  IFS= read -r -d '' content <"$file" || true
  rest=$content
  while [[ $rest =~ $re ]]; do
    found=${BASH_REMATCH[0]}
    out+="${rest%%"$found"*}Bash(${BASH_REMATCH[1]}*)"
    fixed+=("$found → Bash(${BASH_REMATCH[1]}*)")
    rest=${rest#*"$found"}
  done
  [ "${#fixed[@]}" -gt 0 ] || return 0
  [ "$DRY" = 1 ] || printf '%s' "$out$rest" >"$file"
  for found in "${fixed[@]}"; do note rewritten "$found"; done
}

# ---- marked blocks ----

markers() { case $1 in *.md) printf '%s\n%s\n' "$BEGIN_MD" "$END_MD" ;; *) printf '%s\n%s\n' "$BEGIN_SH" "$END_SH" ;; esac; }
has_block() { [ -f "$1" ] && grep -qF "$(markers "$1" | head -1 | cut -c1-17)" "$1"; }
block_body() { awk -v b="$(markers "$1" | head -1 | cut -c1-17)" -v e="$(markers "$1" | tail -1)" \
  'index($0, b) == 1 {on=1; next} $0 == e {on=0; next} on' "$1"; }
# write_with_block <file> <body file> <out>: the file with its block replaced by the body, or appended.
write_with_block() {
  local b e; b=$(markers "$1" | head -1); e=$(markers "$1" | tail -1)
  if has_block "$1"; then
    awk -v b="$b" -v e="$e" -v bp="$(cut -c1-17 <<<"$b")" -v body="$2" '
      index($0, bp) == 1 {print b; while ((getline l < body) > 0) print l; skip=1; next}
      skip && $0 == e {print; skip=0; next} !skip' "$1" >"$3"
  else
    { if [ -s "$1" ]; then cat "$1"; [ -z "$(tail -c1 "$1")" ] || echo; echo; fi
      echo "$b"; cat "$2"; echo "$e"; } >"$3"
  fi
}
without_block() { # without_block <file> <out>
  local e; e=$(markers "$1" | tail -1)
  awk -v bp="$(markers "$1" | head -1 | cut -c1-17)" -v e="$e" 'index($0, bp) == 1 {skip=1; next} skip && $0 == e {skip=0; next} !skip' "$1" |
    awk 'NF {for (; n > 0; n--) print ""; print; next} {n++} END {}' >"$2"
}

install_block() { # install_block <file> <body src>
  local file=$1 body=$2 new old cur
  new=$(sha <"$body"); old=$(old_hash block "$file")
  if has_block "$file"; then
    cur=$(block_body "$file" | sha)
    if [ "$cur" = "$new" ]; then record block "$file" "$new"; note unchanged "$file (block)"; return; fi
    if [ -n "$old" ] && [ "$cur" != "$old" ]; then
      [ "$DRY" = 1 ] || write_with_block "$file" "$body" "$file.factory-new"
      note modified "$file (its factory block was edited: kept; new version in $file.factory-new)"; record block "$file" "$old"; return
    fi
    [ "$DRY" = 1 ] || { write_with_block "$file" "$body" "$TMP/block"; cp "$TMP/block" "$file"; }
    note updated "$file (block)"; record block "$file" "$new"; return
  fi
  [ "$DRY" = 1 ] || { write_with_block "$file" "$body" "$TMP/block"; cp "$TMP/block" "$file"; }
  note added "$file (block appended; the rest of the file is unchanged)"; record block "$file" "$new"
}

# ---- uninstall ----

if [ "$UNINSTALL" = 1 ]; then
  [ -f "$MANIFEST" ] || fail "no $MANIFEST in $TARGET: nothing installed by this installer"
  while IFS=$'\t' read -r kind path hash; do
    case $kind in
      file|base)
        if [ ! -e "$path" ] || [ "$hash" = - ]; then continue; fi
        if [ "$(file_sha "$path")" = "$hash" ]; then
          [ "$DRY" = 1 ] || rm -f -- "$path"; note removed "$path"
          [ "$DRY" = 1 ] || rmdir -p "$(dirname -- "$path")" 2>/dev/null || true
        else note kept "$path (edited locally)"; fi ;;
      block)
        has_block "$path" || continue
        if [ "$(block_body "$path" | sha)" = "$hash" ]; then
          [ "$DRY" = 1 ] || { without_block "$path" "$TMP/out"; cp "$TMP/out" "$path"; [ -s "$path" ] || rm -f -- "$path"; }
          note removed "$path (block; the rest of the file is unchanged)"
        else note kept "$path (its factory block was edited)"; fi ;;
      seed) note kept "$path (yours)" ;;
    esac
  done < <(grep -v '^#' "$MANIFEST")
  [ "$DRY" = 1 ] || rm -f -- "$MANIFEST"
  for line in ${REPORT[@]+"${REPORT[@]}"}; do printf '  %-13s %s\n' "${line%%$'\t'*}" "${line#*$'\t'}"; done
  say "uninstalled$([ "$DRY" = 1 ] && echo ' (dry run: nothing changed)'). Your config.sh and local/ are kept."
  exit 0
fi

# ---- install / update ----

VERSION=$(cat "$FROM/$VERSION_FILE")
# The version this update replaces (empty for a fresh install), read before the manifest is rewritten.
OLD_VERSION=$([ ! -f "$MANIFEST" ] || sed -n 's/^# version //p' "$MANIFEST" | head -1)
say "agent factory $VERSION from $SOURCE_DESC into $TARGET$([ "$DRY" = 1 ] && echo ' (dry run)')"

# Workflows: installed with --with-github, and kept up to date once installed.
if [ -z "$WITH_GITHUB" ] && [ -f "$MANIFEST" ] && grep -q $'^file\t\.github/workflows/' "$MANIFEST"; then WITH_GITHUB=1; fi

while IFS= read -r f; do install_file "$FROM/core/$f" ".factory/core/$f"; done < <(cd "$FROM/core" && find . -type f | sed 's|^\./||' | sort)
for f in LICENSE THIRD_PARTY_NOTICES.md; do [ ! -f "$FROM/$f" ] || install_file "$FROM/$f" ".factory/core/$f"; done
install_file "$FROM/templates/config.example.sh" .factory/config.example.sh
seed_file "$FROM/templates/config.sh" .factory/config.sh
[ ! -f .factory/config.sh ] || [ -L .factory/config.sh ] || fix_folder_rules .factory/config.sh
seed_file "$FROM/templates/local/README.md" .factory/local/README.md
for d in $SKILLS_DIRS; do
  while IFS= read -r f; do install_file "$FROM/skills/$f" "${d%/}/$f"; done < <(cd "$FROM/skills" && find . -type f | sed 's|^\./||' | sort)
done
if [ -n "$WITH_GITHUB" ]; then
  for f in "$FROM"/templates/github/workflows/*.yml; do install_file "$f" ".github/workflows/$(basename "$f")"; done
fi
install_block AGENTS.md "$FROM/templates/agents-block.md"
if has_block CLAUDE.md || ! { [ -f CLAUDE.md ] && grep -qE '^[[:space:]]*@AGENTS\.md' CLAUDE.md; }; then
  install_block CLAUDE.md "$FROM/templates/claude-block.md"
else
  note unchanged "CLAUDE.md (already imports AGENTS.md)"
fi
install_block .gitignore "$FROM/templates/gitignore-block.txt"

# Files of the previous version that this version no longer ships.
if [ -f "$MANIFEST" ]; then
  while IFS=$'\t' read -r kind path hash; do
    case $kind in file|base) ;; *) continue ;; esac
    awk -F'\t' -v k="$kind" -v p="$path" '$1 == k && $2 == p {found=1} END {exit !found}' "$NEW_MANIFEST" && continue
    if [ "$hash" = - ] || [ ! -e "$path" ]; then continue; fi
    if [ "$(file_sha "$path")" = "$hash" ]; then
      [ "$DRY" = 1 ] || rm -f -- "$path"; note removed "$path (no longer part of the factory; it was never edited)"
    else
      note kept "$path (no longer part of the factory, but edited locally: now yours)"
    fi
  done < <(grep -v '^#' "$MANIFEST")
fi

if [ "$DRY" = 0 ]; then
  mkdir -p .factory
  { printf '# agent factory manifest: the files and blocks the installer manages (kind, path, sha256 as installed)\n'
    printf '# version %s\n# source %s\n' "$VERSION" "$SOURCE_DESC"
    [ -z "$REPO_URL" ] || printf '# repo %s\n' "$REPO_URL"
    cat "$NEW_MANIFEST"; } >"$MANIFEST"
fi

for line in ${REPORT[@]+"${REPORT[@]}"}; do
  [ "${line%%$'\t'*}" = unchanged ] || printf '  %-13s %s\n' "${line%%$'\t'*}" "${line#*$'\t'}"
done
count() { local line n=0; for line in ${REPORT[@]+"${REPORT[@]}"}; do [ "${line%%$'\t'*}" != "$1" ] || n=$((n + 1)); done; echo $n; }
# create_priority_labels: the four priority labels of requests on the project's GitHub repository, when missing.
# Never edits an existing label and never fails the installation: any failure prints one note.
create_priority_labels() {
  local l existing ok=1
  if command -v gh >/dev/null && gh auth status >/dev/null 2>&1 && gh repo view >/dev/null 2>&1 &&
    existing=$(gh label list --limit 1000 --json name -q '.[].name' 2>/dev/null); then
    for l in must should could wont; do
      grep -qxF "priority:$l" <<<"$existing" ||
        gh label create "priority:$l" --color BFD4F2 --description "The priority of a request (MoSCoW)" >/dev/null 2>&1 || ok=0
    done
  else
    ok=0
  fi
  [ "$ok" = 1 ] || say "note: the priority labels were not created (needs gh authenticated for the project's GitHub repository); factory doctor creates them"
}
[ "$DRY" = 1 ] || create_priority_labels
# The one-time GitHub migrations of the versions this update crosses; their notice is part of this output and their
# failures never fail the installation.
if [ -n "$OLD_VERSION" ] && [ -f "$FROM/core/bin/priority-migration.sh" ]; then
  if [ "$DRY" = 1 ]; then bash "$FROM/core/bin/priority-migration.sh" --dry-run "$OLD_VERSION" "$VERSION" || true
  else bash "$FROM/core/bin/priority-migration.sh" "$OLD_VERSION" "$VERSION" || true; fi
fi
summary=""; for k in added updated adopted seeded rewritten unchanged removed modified conflict kept kept-deleted; do
  n=$(count "$k"); [ "$n" = 0 ] || summary+="${summary:+, }$n $k"; done
say "done: ${summary:-nothing to do}$([ "$DRY" = 1 ] && echo ' (dry run: nothing changed)')"
if [ "$(count modified)$(count conflict)" != 00 ]; then
  say "merge each *.factory-new into the file next to it (or delete it to keep yours); \`factory doctor\` lists those left."
fi
[ -f .factory/config.sh ] && grep -q 'describe the stack here' .factory/config.sh 2>/dev/null &&
  say "next: edit .factory/config.sh for this project, then run .factory/core/bin/factory doctor"
exit 0
