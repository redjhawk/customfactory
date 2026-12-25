#!/usr/bin/env bash
# tests/changelog-guard.sh [folder]: refuses a changelog check that reads the topmost section of CHANGELOG.md by
# position (#129). Scans folder/*.test.sh and folder/*.test.mjs (default: the tests/ folder of this script) and reports
# each line that reads the first section (an awk counter `n == 1`, a sed range, the first heading by grep, an indexed
# split in Node). A check reads the section of its own version instead (`## <version>`). Fixtures a test builds are not
# checks: heredoc bodies and paths such as "$WORK/CHANGELOG.md" are skipped in shell tests. Line-based: a read spread
# over several lines is not seen. Silent with exit 0 when nothing is found, else one line per read and exit 1.
set -uo pipefail
dir=${1:-$(dirname -- "$0")}
[ -d "$dir" ] || exit 0
files=() rc=0
for f in "$dir"/*.test.sh "$dir"/*.test.mjs; do
  [ -e "$f" ] || continue
  if [ -f "$f" ] && [ -r "$f" ]; then files+=("$f"); else echo "$f:0: cannot be read"; rc=1; fi
done
[ "${#files[@]}" -gt 0 ] || exit "$rc"
# shellcheck disable=SC2016 # the awk program is single-quoted on purpose.
awk '
function report() {
  printf "%s:%d: reads the topmost section of CHANGELOG.md by position; read the section of its own version (## <version>)\n", FILENAME, FNR
  found = 1
}
FNR == 1 { delim = ""; nvars = 0; mjs = (FILENAME ~ /\.test\.mjs$/) }
!mjs {
  if (delim != "") { line = $0; sub(/^\t+/, "", line); if (line == delim) delim = ""; next }
  line = $0
  gsub(/\$[{(A-Za-z_][^ "\047]*\/CHANGELOG\.md/, "", line)
  if (line ~ /CHANGELOG\.md/ &&
      (line ~ /\/\^## \/ *\{ *[A-Za-z_][A-Za-z_0-9]* *\+\+ *\} *[A-Za-z_][A-Za-z_0-9]* *== *1([^0-9]|$)/ ||
       line ~ /\/\^## \/,\/\^## \/p/ ||
       line ~ /grep +-m *1 +["\047]\^## ["\047]/ ||
       line ~ /grep +["\047]\^## ["\047].*\| *head +-(1|n *1)([^0-9]|$)/)) report()
  if (match($0, /(^|[^<])<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z_0-9]*/)) {
    delim = substr($0, RSTART, RLENGTH)
    sub(/^.*<<-?[ \t]*["\047]?/, "", delim)
  }
  next
}
{
  split_ = "\\.split\\(/\\^## /[a-z]*\\)"
  if ($0 ~ /CHANGELOG\.md/) {
    if ($0 ~ (split_ "(\\[1\\]|\\.at\\(|\\.shift\\(\\)|\\.slice\\(1\\)(\\[0\\]|\\.at\\(0\\)|\\.shift\\(\\)))")) { report(); next }
    if (match($0, /(const|let|var) +[A-Za-z_][A-Za-z0-9_]* *=/) && $0 ~ (split_ "(\\.slice\\(1\\))? *;? *$")) {
      name = substr($0, RSTART, RLENGTH)
      sub(/^(const|let|var) +/, "", name); sub(/ *=$/, "", name)
      nvars++
      vname[nvars] = name
      vsliced[nvars] = ($0 ~ (split_ "\\.slice\\(1\\)"))
      next
    }
  }
  for (i = 1; i <= nvars; i++) {
    pre = "(^|[^A-Za-z0-9_$.])" vname[i]
    if (vsliced[i] && $0 ~ (pre "(\\[0\\]|\\.at\\(0\\)|\\.shift\\(\\))")) { report(); break }
    if (!vsliced[i] && $0 ~ (pre "(\\[1\\]|\\.at\\(1\\))")) { report(); break }
  }
}
END { exit found ? 1 : 0 }
' "${files[@]}" || rc=1
exit "$rc"
