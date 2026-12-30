#!/usr/bin/env bash
# The daily release of this repository (docs/RELEASING.md). Every change merged into main leaves one changelog
# fragment, changelog.d/<issue>.md, instead of raising core/VERSION itself:
#
#   Step: patch|minor|major
#
#   ### Upgrade notes        (only when a project must do something; holds an automatic update)
#
#   - ...
#
#   ### Optional notes       (only when a project may do something or should know it)
#
#   - ...
#
#   ### Changes
#
#   - ...
#
# Commands (run from the repository root):
#   check <fragment>...    each fragment is well formed; exit 1 and say why otherwise
#   next                   the version the pending fragments make (core/VERSION raised by their largest step);
#                          prints nothing when there is no fragment
#   apply <version> <date> writes the CHANGELOG.md entry of <version> from the fragments (upgrade notes first,
#                          then optional notes, then changes, each in issue order), sets core/VERSION and removes the fragments
set -euo pipefail

DIR=${CHANGELOG_DIR:-changelog.d}

fragments() { compgen -G "$DIR/*.md" | grep -v '/README\.md$' | sort -t/ -k2 -n || true; }

# check_one <file>: prints the problem, if any.
check_one() {
  local f=$1 step
  [ -f "$f" ] || { echo "$f: no such file"; return; }
  step=$(head -1 "$f")
  [[ $step =~ ^Step:\ (patch|minor|major)$ ]] || { echo "$f: the first line is '$step', expected 'Step: patch', 'Step: minor' or 'Step: major'"; return; }
  grep -qx '### Changes' "$f" || { echo "$f: no '### Changes' section"; return; }
  awk '/^### Changes$/ {on = 1; next} /^### / {on = 0} on && /^- /' "$f" | grep -q . ||
    { echo "$f: the '### Changes' section has no '- ' item"; return; }
  local other
  other=$(grep -E '^#{1,3} ' "$f" | grep -vxE '### (Changes|Upgrade notes|Optional notes)' || true)
  [ -z "$other" ] ||
    { echo "$f: unexpected heading '$(head -1 <<<"$other")' (only '### Upgrade notes', '### Optional notes' and '### Changes')"; return; }
  local name
  for name in 'Upgrade notes' 'Optional notes'; do
    grep -qx "### $name" "$f" || continue
    awk -v h="### $name" '$0 == h {on = 1; next} /^### / {on = 0} on && /^- /' "$f" | grep -q . ||
      { echo "$f: the '### $name' section has no '- ' item"; return; }
  done
}

cmd_check() {
  local f bad=0 msg
  [ $# -gt 0 ] || { echo "usage: release.sh check <fragment>..." >&2; return 2; }
  for f in "$@"; do msg=$(check_one "$f"); [ -z "$msg" ] || { echo "$msg"; bad=1; }; done
  return $bad
}

# section <name> <file>: the body of one ### section, blank lines at both ends trimmed.
section() {
  awk -v h="### $1" '$0 == h {on = 1; next} /^### / {on = 0} on' "$2" |
    sed -e '/./,$!d' | sed -e ':a' -e '/^\n*$/{$d;N;ba' -e '}'
}

cmd_next() {
  local -a files; mapfile -t files < <(fragments)
  [ "${#files[@]}" -gt 0 ] || return 0
  cmd_check "${files[@]}" >&2 || return 1
  local cur rank=0 f s r
  cur=$(cat core/VERSION)
  [[ $cur =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "core/VERSION is '$cur', not X.Y.Z" >&2; return 1; }
  for f in "${files[@]}"; do
    s=$(head -1 "$f"); s=${s#Step: }
    case $s in patch) r=1 ;; minor) r=2 ;; major) r=3 ;; esac
    [ "$r" -le "$rank" ] || rank=$r
  done
  local a b c; IFS=. read -r a b c <<<"$cur"
  case $rank in 1) echo "$a.$b.$((c + 1))" ;; 2) echo "$a.$((b + 1)).0" ;; 3) echo "$((a + 1)).0.0" ;; esac
}

cmd_apply() {
  local v=${1:-} d=${2:-}
  [[ $v =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $d =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo "usage: release.sh apply <X.Y.Z> <YYYY-MM-DD>" >&2; return 2; }
  local -a files; mapfile -t files < <(fragments)
  [ "${#files[@]}" -gt 0 ] || { echo "no fragment in $DIR/: nothing to release" >&2; return 1; }
  cmd_check "${files[@]}" >&2 || return 1
  ! grep -q "^## $v " CHANGELOG.md || { echo "CHANGELOG.md already has an entry for $v" >&2; return 1; }
  local entry notes="" optional="" changes="" f s
  for f in "${files[@]}"; do
    s=$(section 'Upgrade notes' "$f"); [ -z "$s" ] || notes+="$s"$'\n'
    s=$(section 'Optional notes' "$f"); [ -z "$s" ] || optional+="$s"$'\n'
    s=$(section 'Changes' "$f"); changes+="$s"$'\n'
  done
  entry="## $v — $d"$'\n\n'
  [ -z "$notes" ] || entry+="### Upgrade notes"$'\n\n'"$notes"$'\n'
  [ -z "$optional" ] || entry+="### Optional notes"$'\n\n'"$optional"$'\n'
  entry+="### Changes"$'\n\n'"$changes"
  # The entry goes above the first release entry, below the title and any text before it.
  awk -v entry="$entry" '!done && /^## / {printf "%s\n", entry; done = 1} {print} END {if (!done) printf "\n%s", entry}' \
    CHANGELOG.md >CHANGELOG.md.new
  mv CHANGELOG.md.new CHANGELOG.md
  echo "$v" >core/VERSION
  rm -f -- "${files[@]}"
}

case ${1:-} in
  check) shift; cmd_check "$@" ;;
  next) cmd_next ;;
  apply) shift; cmd_apply "$@" ;;
  *) echo "usage: release.sh check <fragment>... | next | apply <X.Y.Z> <YYYY-MM-DD>" >&2; exit 2 ;;
esac
