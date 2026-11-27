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
#   - The seeds (.factory/config.sh, .factory/local/) are created once and then belong to you: never touched again.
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
elif [ "$UNINSTALL" = 0 ]; then
  [ -n "$REF" ] || fail "give --from <checkout> or --ref <tag>"
  [ -n "$REPO_URL" ] || fail "--ref needs --repo <https://github.com/owner/repo> (or FACTORY_REPO_URL)"
  command -v curl >/dev/null || fail "curl is required to download $REF"
  curl -fsSL "${REPO_URL%/}/archive/refs/tags/$REF.tar.gz" -o "$TMP/src.tar.gz" || fail "could not download $REF from $REPO_URL"
  got=$(file_sha "$TMP/src.tar.gz")
  if [ -n "$SHA" ]; then [ "$got" = "$SHA" ] || fail "checksum mismatch for $REF: expected $SHA, got $got"
  else say "note: no --sha256 given; downloaded archive has sha256 $got"; fi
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
    do_side "$src" "$dst"; note modified "$dst (edited locally: kept; new version in $dst.factory-new)"; record file "$dst" "$old"
  fi
}

# seed_file <src> <dst>: created once, then the project's own.
seed_file() {
  if [ -e "$1" ] && [ ! -e "$2" ]; then
    do_write "$1" "$2"; note seeded "$2"
  fi
  if [ -e "$2" ] || [ "$DRY" = 1 ]; then record seed "$2" ""; fi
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
      file)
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
say "agent factory $VERSION from $SOURCE_DESC into $TARGET$([ "$DRY" = 1 ] && echo ' (dry run)')"

# Workflows: installed with --with-github, and kept up to date once installed.
if [ -z "$WITH_GITHUB" ] && [ -f "$MANIFEST" ] && grep -q $'^file\t\.github/workflows/' "$MANIFEST"; then WITH_GITHUB=1; fi

while IFS= read -r f; do install_file "$FROM/core/$f" ".factory/core/$f"; done < <(cd "$FROM/core" && find . -type f | sed 's|^\./||' | sort)
for f in LICENSE THIRD_PARTY_NOTICES.md; do [ ! -f "$FROM/$f" ] || install_file "$FROM/$f" ".factory/core/$f"; done
install_file "$FROM/templates/config.example.sh" .factory/config.example.sh
seed_file "$FROM/templates/config.sh" .factory/config.sh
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
    [ "$kind" = file ] || continue
    awk -F'\t' -v p="$path" '$1 == "file" && $2 == p {found=1} END {exit !found}' "$NEW_MANIFEST" && continue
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
    cat "$NEW_MANIFEST"; } >"$MANIFEST"
fi

for line in ${REPORT[@]+"${REPORT[@]}"}; do
  [ "${line%%$'\t'*}" = unchanged ] || printf '  %-13s %s\n' "${line%%$'\t'*}" "${line#*$'\t'}"
done
count() { local line n=0; for line in ${REPORT[@]+"${REPORT[@]}"}; do [ "${line%%$'\t'*}" != "$1" ] || n=$((n + 1)); done; echo $n; }
summary=""; for k in added updated adopted seeded unchanged removed modified conflict kept kept-deleted; do
  n=$(count "$k"); [ "$n" = 0 ] || summary+="${summary:+, }$n $k"; done
say "done: ${summary:-nothing to do}$([ "$DRY" = 1 ] && echo ' (dry run: nothing changed)')"
if [ "$(count modified)$(count conflict)" != 00 ]; then
  say "merge each *.factory-new into the file next to it (or delete it to keep yours); \`factory doctor\` lists those left."
fi
[ -f .factory/config.sh ] && grep -q 'describe the stack here' .factory/config.sh 2>/dev/null &&
  say "next: edit .factory/config.sh for this project, then run .factory/core/bin/factory doctor"
exit 0
