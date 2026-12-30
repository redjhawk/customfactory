#!/usr/bin/env bash
# tests/changelog-guard.sh [folder]: refuses a changelog check that reads the topmost section of CHANGELOG.md by
# position (#129). Scans folder/*.test.sh and folder/*.test.mjs (default: the tests/ folder of this script) and reports
# each line that reads the first section (an awk counter `n == 1`, a sed range, the first heading by grep, an indexed
# split in Node). A check reads the section of its own version instead (`## <version>`). Fixtures a test builds are not
# checks: heredoc bodies and paths such as "$WORK/CHANGELOG.md" are skipped in shell tests. In Node, a variable assigned
# from a readFileSync of CHANGELOG.md counts as the changelog when a later line of the same file splits it (#216).
# A read through join/resolve from a temporary directory is a fixture, not the changelog (#255): tmpdir() or os.tmpdir(),
# or a variable assigned from mkdtemp or mkdtempSync on that or an earlier line, also wrapped
# (realpathSync(mkdtempSync(...))) or assigned on a separate line from its declaration (let dir; dir = mkdtempSync(...)).
# Line-based: a read whose single statement spans several lines, a heading pattern built in a variable and a changelog
# text passed through a function or another file are not seen. Silent with exit 0 when nothing is found, else one line
# per read and exit 1.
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
# A read through join/resolve whose first argument is a temporary directory: a fixture changelog, not the repository one.
function tmpread(s,   i, pre) {
  pre = "readFileSync\\( *(path\\.)?(join|resolve)\\( *"
  if (s ~ (pre "(os\\.)?tmpdir\\(\\)")) return 1
  for (i = 1; i <= ntmp; i++)
    if (s ~ (pre tmpv[i] " *[,)]")) return 1
  return 0
}
FNR == 1 { delim = ""; nvars = 0; ntext = 0; ntmp = 0; mjs = (FILENAME ~ /\.test\.mjs$/) }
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
  # A temporary-directory variable: any assignment whose right-hand side calls mkdtemp or mkdtempSync, declared or
  # not, wrapped or not (leftmost assignment of its statement: the right-hand side stops at `;`). `==`, `=>` and
  # `obj.dir =` are not assignments of a name.
  if (match($0, /(^|[^A-Za-z0-9_$.])((const|let|var) +)?[A-Za-z_][A-Za-z0-9_]* *=[^=>][^;]*mkdtemp(Sync)?\(/)) {
    name = substr($0, RSTART, RLENGTH)
    sub(/^[^A-Za-z_]/, "", name); sub(/^(const|let|var) +/, "", name); sub(/ *=.*$/, "", name)
    ntmp++
    tmpv[ntmp] = name
  }
  if ($0 ~ /readFileSync\(/ && $0 ~ /CHANGELOG\.md/ && $0 !~ /\.split\(/ &&
      match($0, /(const|let|var) +[A-Za-z_][A-Za-z0-9_]* *=/)) {
    if (!tmpread($0)) {
      name = substr($0, RSTART, RLENGTH)
      sub(/^(const|let|var) +/, "", name); sub(/ *=$/, "", name)
      ntext++
      tname[ntext] = name
    }
    next
  }
  named = ($0 ~ /CHANGELOG\.md/)
  for (i = 1; !named && i <= ntext; i++)
    if ($0 ~ ("(^|[^A-Za-z0-9_$.])" tname[i] "\\.split\\(/\\^## ")) named = 1
  if (named) {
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
