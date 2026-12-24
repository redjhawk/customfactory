# The merge of the base branch after the TDD red commit (#197): a conflict in a locked file where both sides only added
# lines is resolved by keeping both sides, the change's lines first.
# Sourced by factory.sh after gates.sh; not executable alone.
# shellcheck shell=bash

# is_locked_path <path>: the file is locked with the tests (it matches the test file pattern or a FACTORY_LOCKED_EXTRA
# glob), so after the TDD red commit no agent may resolve a conflict in it.
is_locked_path() {
  local g
  grep -qE "$FACTORY_TEST_FILE_PATTERN" <<<"$1" && return 0
  for g in "${FACTORY_LOCKED_EXTRA[@]}"; do
    # shellcheck disable=SC2053 # a glob, matched as such
    [[ $1 == $g ]] && return 0
  done
  return 1
}

# backticked <paths>: the space-separated paths, each in backticks, for a comment.
backticked() {
  local f out=""
  for f in $1; do out+="\`$f\` "; done
  printf '%s' "${out% }"
}

# The awk pass over a `git merge-file --diff3` output. Each conflicted block is resolved when its common lines are kept,
# unchanged and in order, by both sides: before each common line, and after the last, the change's added lines come
# first, then the base's. Prints nothing and exits 1 when any block fails, so a file is never half-merged.
# shellcheck disable=SC2016 # awk, not shell
KEEP_BOTH_AWK='
function put(s) { out[++n] = s }
# align(side, len, pos): pos[k] is the line of side that holds common line k (leftmost match); 0 when one is missing.
function align(side, len, pos,    i, k) {
  i = 1
  for (k = 1; k <= nb; k++) {
    while (i <= len && side[i] != b[k]) i++
    if (i > len) return 0
    pos[k] = i++
  }
  return 1
}
function resolve(    k, i, io, it, po, pt) {
  if (!align(o, no, po) || !align(t, nt, pt)) { bad = 1; return }
  io = 1; it = 1
  for (k = 1; k <= nb; k++) {
    for (i = io; i < po[k]; i++) put(o[i])
    for (i = it; i < pt[k]; i++) put(t[i])
    put(b[k]); io = po[k] + 1; it = pt[k] + 1
  }
  for (i = io; i <= no; i++) put(o[i])
  for (i = it; i <= nt; i++) put(t[i])
}
state == 0 && $0 == "<<<<<<< ours" { state = 1; no = nb = nt = 0; next }
state == 0 { put($0); next }
state == 1 && $0 == "||||||| base" { state = 2; next }
state == 1 { o[++no] = $0; next }
state == 2 && $0 == "=======" { state = 3; next }
state == 2 { b[++nb] = $0; next }
state == 3 && $0 == ">>>>>>> theirs" { state = 0; resolve(); next }
state == 3 { t[++nt] = $0; next }
END {
  if (bad || state != 0) exit 1
  for (i = 1; i <= n; i++) print out[i]
}'

# keep_both_file <path> <out>: writes to <out> the unmerged <path> with each conflicted block resolved by keeping both
# sides, when every block is additions only. Returns 1, writing nothing usable, when a side removed or changed a common
# line, when a version is missing (delete/modify, add/add, rename), when a version is binary, or on any failure.
keep_both_file() {
  local path=$1 out=$2 dir s rc=0
  [ "$(git ls-files -u -- "$path" | awk '{print $3}' | sort -u | tr -d '\n')" = 123 ] || return 1
  dir=$(mktemp -d) || return 1
  for s in 1 2 3; do
    git show ":$s:$path" >"$dir/$s" 2>/dev/null || { rm -rf "$dir"; return 1; }
    if [ "$(tr -d '\0' <"$dir/$s" | wc -c)" != "$(wc -c <"$dir/$s")" ]; then rm -rf "$dir"; return 1; fi
  done
  git merge-file -p --diff3 -L ours -L base -L theirs "$dir/2" "$dir/1" "$dir/3" >"$dir/merged" 2>/dev/null || rc=$?
  if [ "$rc" -gt 127 ] || ! awk "$KEEP_BOTH_AWK" "$dir/merged" >"$out"; then rm -rf "$dir"; return 1; fi
  # awk ends every line with a newline: keep a file that had none without it.
  if [ -s "$dir/merged" ] && [ -n "$(tail -c1 "$dir/merged")" ]; then truncate -s -1 "$out"; fi
  rm -rf "$dir"
}

# keep_both_locked <file>...: resolves the conflicted locked files by keeping both sides, all or none. When every file
# qualifies, each is written and staged, and its name logged; BOTH_FILES lists them. Otherwise nothing is written, the
# files that cannot be kept by both sides are in MERGE_STOP_FILES, and it returns 1.
keep_both_locked() {
  local dir f i=0
  BOTH_FILES="" MERGE_STOP_FILES=""
  dir=$(mktemp -d) || return 1
  for f in "$@"; do
    i=$((i + 1))
    keep_both_file "$f" "$dir/$i" || MERGE_STOP_FILES+="$f "
  done
  MERGE_STOP_FILES=${MERGE_STOP_FILES% }
  if [ -n "$MERGE_STOP_FILES" ]; then rm -rf "$dir"; return 1; fi
  i=0
  for f in "$@"; do
    i=$((i + 1))
    if ! { cat "$dir/$i" >"$f" && git add -- "$f"; }; then rm -rf "$dir"; return 1; fi
    log "merge conflict in $f: merged keeping both sides (the change's lines, then the base's)"
    BOTH_FILES+="$f "
  done
  BOTH_FILES=${BOTH_FILES% }
  rm -rf "$dir"
}
