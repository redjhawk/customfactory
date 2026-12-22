#!/usr/bin/env bash
# The topmost-section guard (#129): fails on a changelog check of tests/ that reads the topmost section of CHANGELOG.md
# by position, naming its file and line. Usage: bash tests/changelog-guard.sh [<tests dir>]
# Scans <dir>/*.test.sh and <dir>/*.test.mjs (not recursive). Line-based: a read spread over several lines is not seen.
set -uo pipefail

DIR=${1:-$(cd -- "$(dirname -- "$0")" && pwd)}
MESSAGE='reads the topmost section of CHANGELOG.md by position; read the section of its own version (## <version>)'

# The awk program: kind=sh or kind=mjs. Prints <file>:<line>: <message> for each topmost read.
# shellcheck disable=SC2016
PROGRAM='
function report() { printf "%s:%d: %s\n", FILENAME, FNR, msg }
function sh_line(line,   d) {
  if (delim != "") {
    d = line
    if (strip_tabs) sub(/^\t+/, "", d)
    if (d == delim) delim = ""
    return
  }
  heredoc_start(line)
  gsub(/\$[{(A-Za-z_][^ "\047]*\/CHANGELOG\.md/, "", line)
  if (line !~ /CHANGELOG\.md/) return
  if (line ~ /\/\^## \// && line ~ /[A-Za-z_][A-Za-z0-9_]*\+\+/ && line ~ /[A-Za-z_][A-Za-z0-9_]* *== *1([^0-9.]|$)/) report()
  else if (line ~ /sed .*\/\^## \/,\/\^## \/p/) report()
  else if (line ~ /grep +-m *1 +["\047]\^## ["\047]/) report()
  else if (line ~ /grep +["\047]\^## ["\047].*\| *head +-(n *)?1([^0-9]|$)/) report()
}
# A heredoc opened on this line (<<EOF, <<-EOF, <<\047EOF\047, <<"EOF"; not <<<): its body is skipped.
function heredoc_start(line,   s) {
  gsub(/<<</, "", line)
  if (!match(line, /<<-? *["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) return
  s = substr(line, RSTART + 2, RLENGTH - 2)
  strip_tabs = (s ~ /^-/)
  sub(/^-/, "", s); gsub(/[ "\047]/, "", s)
  delim = s
}
function mjs_line(line,   v) {
  if (line ~ /CHANGELOG\.md/) {
    if (line ~ /\.split\(\/\^## \/[a-z]*\)(\[1\]|\.slice\(1\)\[0\]|\.shift\(\)|\.at\()/) { report(); return }
    if (match(line, /(const|let|var) +[A-Za-z_$][A-Za-z0-9_$]* *=.*\.split\(\/\^## \//)) {
      v = line
      sub(/^.*(const|let|var) +/, "", v); sub(/[^A-Za-z0-9_$].*$/, "", v)
      split_var = v
      sliced = (line ~ /\.split\(\/\^## \/[a-z]*\)\.slice\(1\)/)
      return
    }
  }
  if (split_var == "") return
  if (sliced && (index(line, split_var "[0]") || index(line, split_var ".at(0)") || index(line, split_var ".shift()"))) report()
  else if (!sliced && index(line, split_var "[1]")) report()
}
FNR == 1 { delim = ""; split_var = "" }
kind == "sh" { sh_line($0) }
kind == "mjs" { mjs_line($0) }
'

status=0
files=()
shopt -s nullglob
for f in "$DIR"/*.test.sh "$DIR"/*.test.mjs; do files+=("$f"); done
shopt -u nullglob
[ "${#files[@]}" -gt 0 ] || exit 0
while IFS= read -r f; do
  if [ ! -r "$f" ] || [ ! -f "$f" ]; then
    printf '%s:0: cannot be read\n' "$f"
    status=1
    continue
  fi
  kind="sh"
  [[ $f != *.mjs ]] || kind="mjs"
  out=$(awk -v kind="$kind" -v msg="$MESSAGE" "$PROGRAM" "$f") || { printf '%s:0: cannot be read\n' "$f"; status=1; continue; }
  [ -z "$out" ] || { printf '%s\n' "$out"; status=1; }
done < <(printf '%s\n' "${files[@]}" | LC_ALL=C sort)
exit $status
