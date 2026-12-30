#!/usr/bin/env bash
# The daily release (docs/RELEASING.md): tools/release.sh turns the changelog fragments of changelog.d/ into one
# release, and the local green gate (.factory/local/gates.sh) asks every change for its own fragment instead of a
# version. Each case runs in a scratch repository. Offline.
set -uo pipefail
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
is() { [ "$2" = "$3" ] || printf '%s: got [%s], expected [%s]\n' "$1" "$2" "$3"; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
REL=$ROOT/tools/release.sh
G() { git -c user.name=t -c user.email=t@t "$@"; }

# repo <version>: a scratch repository at that version, with a CHANGELOG.md holding its entry.
repo() {
  local d
  d=$(mktemp -d "$TMP/r.XXXX")
  mkdir -p "$d/core" "$d/changelog.d"
  echo "$1" >"$d/core/VERSION"
  printf '# Changelog\n\n## %s — 2026-12-01\n\n### Changes\n\n- Earlier.\n' "$1" >"$d/CHANGELOG.md"
  printf 'readme\n' >"$d/changelog.d/README.md"
  echo "$d"
}
# frag <repo> <name> <step> <change> [upgrade note]
frag() {
  { echo "Step: $3"; echo
    [ -z "${5:-}" ] || printf '### Upgrade notes\n\n- %s\n\n' "$5"
    printf '### Changes\n\n- %s\n' "$4"
  } >"$1/changelog.d/$2.md"
}

echo "tools/release.sh next"
R=$(repo 1.2.10)
p=""; p+=$(is "no fragment" "$(cd "$R" && "$REL" next)" "")
frag "$R" 154 patch "Interview evaluation."
p+=$(is "one patch" "$(cd "$R" && "$REL" next)" "1.2.11")
frag "$R" 180 minor "Retry the log."
p+=$(is "patch and minor" "$(cd "$R" && "$REL" next)" "1.3.0")
frag "$R" 9 major "Rename a stage."
p+=$(is "patch, minor and major" "$(cd "$R" && "$REL" next)" "2.0.0")
expect "next raises core/VERSION by the largest step of the fragments, and prints nothing without one" "$p"

echo "tools/release.sh apply"
R=$(repo 1.2.10)
frag "$R" 180 minor "Retry the log." "Grant Actions read."
frag "$R" 20 patch "Fix a typo."
(cd "$R" && "$REL" apply 1.3.0 2026-12-22) >/dev/null 2>&1
expected=$(cat <<'EOF'
# Changelog

## 1.3.0 — 2026-12-22

### Upgrade notes

- Grant Actions read.

### Changes

- Fix a typo.
- Retry the log.

## 1.2.10 — 2026-12-01

### Changes

- Earlier.
EOF
)
p=""
p+=$(is "CHANGELOG.md" "$(cat "$R/CHANGELOG.md")" "$expected")
p+=$(is "core/VERSION" "$(cat "$R/core/VERSION")" "1.3.0")
p+=$(is "files left in changelog.d" "$(cd "$R/changelog.d" && ls)" "README.md")
expect "apply writes one entry above the last release (notes, then changes, in issue order), sets the version, removes the fragments" "$p"

R=$(repo 1.2.10)
frag "$R" 20 patch "Fix a typo."
(cd "$R" && "$REL" apply 1.2.11 2026-12-22) >/dev/null 2>&1
p=""; grep -q '### Upgrade notes' "$R/CHANGELOG.md" && p="the entry has an Upgrade notes section although no fragment has one"
expect "apply leaves out Upgrade notes when no fragment has any" "$p"

R=$(repo 1.2.10)
p=""; (cd "$R" && "$REL" apply 1.2.11 2026-12-22) >/dev/null 2>&1 && p="apply succeeded without a fragment"
p+=$(is "CHANGELOG.md unchanged" "$(grep -c '^## ' "$R/CHANGELOG.md")" "1")
expect "apply refuses to release without a fragment" "$p"

echo "tools/release.sh check"
R=$(repo 1.0.0)
frag "$R" 1 patch "Good."
printf 'Step: tiny\n\n### Changes\n\n- x\n' >"$R/changelog.d/2.md"
printf 'Step: patch\n\n### Changes\n\n' >"$R/changelog.d/3.md"
printf 'Step: patch\n\n## 1.0.1\n\n### Changes\n\n- x\n' >"$R/changelog.d/4.md"
printf '### Changes\n\n- x\n' >"$R/changelog.d/5.md"
p=""
(cd "$R" && "$REL" check changelog.d/1.md) >/dev/null || p+="a good fragment is refused"$'\n'
for n in 2 3 4 5; do (cd "$R" && "$REL" check "changelog.d/$n.md") >/dev/null && p+="changelog.d/$n.md is accepted"$'\n'; done
(cd "$R" && "$REL" next) >/dev/null 2>&1 && p+="next accepts malformed fragments"$'\n'
expect "check refuses a bad step, an empty Changes section, a version heading and a missing step line" "$p"

# ---- optional notes, separate from upgrade notes (#253) ----
echo "tools/release.sh: upgrade notes and optional notes"
# notes_frag <repo> <name> <step> <change> <upgrade note|""> <optional note|"">: a fragment with the notes given
notes_frag() {
  { echo "Step: $3"; echo
    [ -z "$5" ] || printf '### Upgrade notes\n\n- %s\n\n' "$5"
    [ -z "$6" ] || printf '### Optional notes\n\n- %s\n\n' "$6"
    printf '### Changes\n\n- %s\n' "$4"
  } >"$1/changelog.d/$2.md"
}
# run_check <repo> <fragment>: check on it; its output in OUT, its status in RC
run_check() { RC=0; OUT=$(cd "$1" && "$REL" check "$2" 2>&1) || RC=$?; }

R=$(repo 1.0.0)
notes_frag "$R" 1 patch "Changes only." "" ""
notes_frag "$R" 2 patch "With upgrade notes." "Grant Actions read." ""
notes_frag "$R" 3 minor "With optional notes." "" "FACTORY_LOG_ATTEMPTS tunes the retries."
notes_frag "$R" 4 patch "With both." "Rename FACTORY_X." "FACTORY_Y is worth a try."
p=""
for n in 1 2 3 4; do
  run_check "$R" "changelog.d/$n.md"
  [ "$RC" = 0 ] || p+="changelog.d/$n.md is refused: $OUT"$'\n'
done
out=$(cd "$R" && "$REL" check changelog.d/1.md changelog.d/2.md changelog.d/3.md changelog.d/4.md 2>&1) || p+="the four forms together are refused: $out"$'\n'
p+=$(is "next with the four forms pending" "$(cd "$R" && "$REL" next 2>&1)" "1.1.0")
expect "TC-001 check accepts a fragment with Changes only, with Upgrade notes, with Optional notes and with both, alone and together" "$p"

R=$(repo 1.0.0)
printf 'Step: patch\n\n### Optional notes\n### Changes\n\n- x\n' >"$R/changelog.d/1.md"
printf 'Step: patch\n\n### Optional notes\n\n\n\n### Changes\n\n- x\n' >"$R/changelog.d/2.md"
printf 'Step: patch\n\n### Changes\n\n- x\n\n### Optional notes\n' >"$R/changelog.d/3.md"
p=""
for n in 1 2 3; do
  run_check "$R" "changelog.d/$n.md"
  [ "$RC" != 0 ] || p+="changelog.d/$n.md (Optional notes without an item) is accepted"$'\n'
  grep -qF "changelog.d/$n.md: the '### Optional notes' section has no '- ' item" <<<"$OUT" ||
    p+="changelog.d/$n.md: the message does not name the file and the empty Optional notes section: $OUT"$'\n'
done
expect "TC-002 check refuses an Optional notes section with no '- ' item (directly followed by Changes, only blank lines, at the end of the file), naming the file and the section" "$p"

R=$(repo 1.0.0)
printf 'Step: patch\n\n### Upgrade notes\n\nNothing to do, really.\n\n### Optional notes\n\n- y\n\n### Changes\n\n- x\n' >"$R/changelog.d/1.md"
printf 'Step: patch\n\n### Upgrade notes\n\nSome prose.\n\n### Changes\n\n- x\n' >"$R/changelog.d/2.md"
p=""
for n in 1 2; do
  run_check "$R" "changelog.d/$n.md"
  [ "$RC" != 0 ] || p+="changelog.d/$n.md (Upgrade notes with prose and no item) is accepted"$'\n'
  grep -qF "changelog.d/$n.md: the '### Upgrade notes' section has no '- ' item" <<<"$OUT" ||
    p+="changelog.d/$n.md: the message does not name the file and the empty Upgrade notes section: $OUT"$'\n'
done
expect "TC-003 check refuses an Upgrade notes section with prose and no '- ' item, next to a valid Optional notes section or alone, naming the file and the section" "$p"

R=$(repo 1.0.0)
printf 'Step: patch\n\n### Optional Notes\n\n- y\n\n### Changes\n\n- x\n' >"$R/changelog.d/1.md"
printf 'Step: patch\n\n### Notes\n\n- y\n\n### Changes\n\n- x\n' >"$R/changelog.d/2.md"
printf 'Step: patch\n\n### Changes\n\n- x\n\n## Changes\n\n- z\n' >"$R/changelog.d/3.md"
printf 'Step: patch\n\n# Title\n\n### Changes\n\n- x\n' >"$R/changelog.d/4.md"
notes_frag "$R" 5 patch "Valid." "" "A valid optional note."
p=""
hs=("### Optional Notes" "### Notes" "## Changes" "# Title")
for n in 1 2 3 4; do
  h=${hs[$((n - 1))]}
  run_check "$R" "changelog.d/$n.md"
  [ "$RC" != 0 ] || p+="changelog.d/$n.md (heading '$h') is accepted"$'\n'
  grep -qF "changelog.d/$n.md" <<<"$OUT" && grep -qF "'$h'" <<<"$OUT" ||
    p+="changelog.d/$n.md: the message does not name the file and the heading '$h': $OUT"$'\n'
done
run_check "$R" changelog.d/5.md
[ "$RC" = 0 ] || p+="the valid fragment with Optional notes next to them is refused: $OUT"$'\n'
expect "TC-004 check refuses the headings '### Optional Notes', '### Notes', '## Changes' and '# Title', naming the file and the heading, and accepts a valid fragment beside them" "$p"

p=""
for bad in $'Step: patch\n\n### Optional notes\n\n### Changes\n\n- x' $'Step: patch\n\n### Notes\n\n- y\n\n### Changes\n\n- x'; do
  R=$(repo 1.2.10)
  notes_frag "$R" 10 minor "A valid change." "" "A valid optional note."
  printf '%s\n' "$bad" >"$R/changelog.d/20.md"
  snap=$(mktemp -d "$TMP/snap.XXXX")
  cp -a "$R/." "$snap/"
  run_check "$R" changelog.d/20.md
  want=$OUT
  [ -n "$want" ] && grep -qF 'changelog.d/20.md' <<<"$want" || p+="check gives no message naming changelog.d/20.md: $want"$'\n'
  RC=0; got=$(cd "$R" && "$REL" next 2>&1) || RC=$?
  [ "$RC" != 0 ] || p+="next succeeds with the invalid fragment: $got"$'\n'
  grep -qF -- "$want" <<<"$got" || p+="next does not print check's message [$want]: $got"$'\n'
  RC=0; got=$(cd "$R" && "$REL" apply 1.3.0 2026-12-22 2>&1) || RC=$?
  [ "$RC" != 0 ] || p+="apply succeeds with the invalid fragment"$'\n'
  grep -qF -- "$want" <<<"$got" || p+="apply does not print check's message [$want]: $got"$'\n'
  d=$(diff -r "$snap" "$R" 2>&1) || p+="next or apply changed files: $d"$'\n'
done
expect "TC-005 next and apply refuse a pending invalid fragment (empty Optional notes, heading '### Notes'), print check's message and change no file, not even the valid fragment" "$p"

echo "tools/release.sh apply: upgrade notes, then optional notes, then changes"
R=$(repo 1.2.10)
notes_frag "$R" 10 minor "change-10" "" "opt-A"
notes_frag "$R" 20 patch "change-20" "up-B" ""
notes_frag "$R" 30 patch "change-30" "up-D" "opt-C"
(cd "$R" && "$REL" apply 1.3.0 2026-12-22) >/dev/null 2>&1
expected=$(cat <<'EOF'
# Changelog

## 1.3.0 — 2026-12-22

### Upgrade notes

- up-B
- up-D

### Optional notes

- opt-A
- opt-C

### Changes

- change-10
- change-20
- change-30

## 1.2.10 — 2026-12-01

### Changes

- Earlier.
EOF
)
expect "TC-006 apply writes Upgrade notes, then Optional notes, then Changes, each with the items of the fragments in issue order" \
  "$(is "CHANGELOG.md" "$(cat "$R/CHANGELOG.md")" "$expected")"

# entry_of <repo> <version>: the section '## <version> ...' of its CHANGELOG.md
entry_of() { awk -v v="## $2 " 'index($0, v) == 1 {on = 1; print; next} /^## / {on = 0} on' "$1/CHANGELOG.md"; }
R=$(repo 1.2.10)
notes_frag "$R" 10 minor "change-10" "" "opt-A"
(cd "$R" && "$REL" apply 1.3.0 2026-12-22) >/dev/null 2>&1
e=$(entry_of "$R" 1.3.0)
p=""
grep -qx '### Optional notes' <<<"$e" || p+="the entry has no '### Optional notes' section: $e"$'\n'
grep -qx '### Changes' <<<"$e" || p+="the entry has no '### Changes' section: $e"$'\n'
grep -q 'Upgrade notes' <<<"$e" && p+="the entry has an Upgrade notes heading although no fragment has upgrade notes: $e"$'\n'
R=$(repo 1.2.10)
notes_frag "$R" 20 patch "change-20" "up-B" ""
(cd "$R" && "$REL" apply 1.2.11 2026-12-22) >/dev/null 2>&1
e=$(entry_of "$R" 1.2.11)
grep -qx '### Upgrade notes' <<<"$e" || p+="the entry of upgrade notes only has no '### Upgrade notes' section: $e"$'\n'
grep -q 'Optional notes' <<<"$e" && p+="the entry has an Optional notes heading although no fragment has optional notes: $e"$'\n'
expect "TC-007 apply writes only the notes sections that some fragment has: optional notes alone give no Upgrade notes heading, and the reverse" "$p"

R=$(repo 1.2.10)
notes_frag "$R" 10 patch "change-10" "" ""
notes_frag "$R" 20 patch "change-20" "" ""
(cd "$R" && "$REL" apply 1.2.11 2026-12-22) >/dev/null 2>&1
e=$(entry_of "$R" 1.2.11)
p=""
grep -qE '^### (Upgrade|Optional) notes' <<<"$e" && p+="the entry has a notes heading although no fragment has notes: $e"$'\n'
grep -qx '### Changes' <<<"$e" || p+="the entry has no Changes section: $e"$'\n'
empty=$(grep -v '^$' <<<"$e" | awk '/^#/ && prev ~ /^###/ {print prev} {prev = $0}')
[ -z "$empty" ] || p+="the entry has an empty heading: $empty"$'\n'
expect "TC-008 apply with fragments without notes writes neither notes heading and no empty heading" "$p"

# ---- the local green gate ----
echo "the local green gate"
# gate_repo: a main branch with a release, and a work branch for issue 154; prints the work tree.
gate_repo() {
  local d
  d=$(mktemp -d "$TMP/g.XXXX")
  G init -q -b main "$d/origin" && (
    cd "$d/origin" || exit 1
    mkdir -p core changelog.d tools
    cp "$REL" tools/release.sh
    echo 1.2.10 >core/VERSION
    printf '# Changelog\n\n## 1.2.10 — 2026-12-01\n\n### Changes\n\n- Earlier.\n' >CHANGELOG.md
    printf 'readme\n' >changelog.d/README.md
    G add -A && G commit -qm base
  )
  G clone -q "$d/origin" "$d/work" && (cd "$d/work" && G switch -qc ai-dev/issue-154)
  echo "$d/work"
}
green() { (cd "$1" && FACTORY_BASE_BRANCH=main ISSUE=154 bash -c 'source "$0"; local_gate_green' "$ROOT/.factory/local/gates.sh" 2>&1); }

W=$(gate_repo)
frag "$W" 154 patch "Interview evaluation."
p=""; out=$(green "$W") || p="the gate fails: $out"
expect "the gate passes with changelog.d/<issue>.md and core/VERSION and CHANGELOG.md untouched" "$p"

W=$(gate_repo)
p=""; out=$(green "$W") && p="the gate passes without a fragment"
grep -q 'changelog.d/154.md' <<<"$out" || p+="the message does not name changelog.d/154.md: $out"
expect "the gate fails without the change's fragment, naming the file to write" "$p"

W=$(gate_repo)
frag "$W" 154 patch "Interview evaluation."
echo 1.2.11 >"$W/core/VERSION"
p=""; out=$(green "$W") && p="the gate passes with core/VERSION raised"
expect "the gate fails when the change raises core/VERSION" "$p"

W=$(gate_repo)
frag "$W" 154 patch "Interview evaluation."
printf '\n## 1.2.11 — 2026-12-22\n' >>"$W/CHANGELOG.md"
p=""; out=$(green "$W") && p="the gate passes with CHANGELOG.md edited"
expect "the gate fails when the change edits CHANGELOG.md" "$p"

W=$(gate_repo)
printf 'Step: small\n\n### Changes\n\n- x\n' >"$W/changelog.d/154.md"
p=""; out=$(green "$W") && p="the gate passes with a malformed fragment"
expect "the gate fails on a malformed fragment" "$p"

# ---- the documents agree ----
echo "documents"
p=""
grep -q 'changelog.d/' "$ROOT/.factory/local/prompts/implement.md" || p+="prompts/implement.md does not ask for changelog.d/<issue>.md"$'\n'
grep -q 'core/VERSION' "$ROOT/.factory/local/prompts/implement.md" &&
  grep -qiE 'raise .core/VERSION' "$ROOT/.factory/local/prompts/implement.md" && p+="prompts/implement.md still asks to raise core/VERSION"$'\n'
grep -q 'changelog.d/' "$ROOT/.factory/local/prompts/review-spec.md" || p+="prompts/review-spec.md does not check the fragment's step"$'\n'
grep -q 'changelog.d/' "$ROOT/docs/RELEASING.md" || p+="docs/RELEASING.md does not describe changelog.d/"$'\n'
grep -qE '^\s*- cron:' "$ROOT/.github/workflows/auto-release.yml" || p+="auto-release.yml has no schedule"$'\n'
grep -q "paths: \['core/VERSION'\]" "$ROOT/.github/workflows/auto-release.yml" && p+="auto-release.yml still runs on a push of core/VERSION"$'\n'
expect "the prompts, RELEASING.md and auto-release.yml describe the daily release" "$p"

p=""
paths=$(grep -E '^FACTORY_CODE_PATHS=' "$ROOT/.factory/config.sh")
grep -qF '"changelog.d/*.md"' <<<"$paths" || p+="the code stages cannot write changelog.d/*.md: $paths"$'\n'
grep -qF '"CHANGELOG.md"' <<<"$paths" && p+="the code stages may still write CHANGELOG.md: $paths"$'\n'
expect "the code stages may write their fragment in changelog.d/ and no longer CHANGELOG.md" "$p"

# The entry of #253: its fragment until the release, then CHANGELOG.md; both are read.
p=""
for f in "$ROOT"/changelog.d/*.md; do
  [ "$(basename "$f")" = README.md ] && continue
  o=$(cd "$ROOT" && "$REL" check "changelog.d/$(basename "$f")" 2>&1) || p+="$o"$'\n'
done
# Every '- ' item of a '### Changes' section, one per line (continuation lines joined).
items=$(awk 'function flush() {if (item != "") print item; item = ""}
  FNR == 1 {flush(); on = 0}
  /^### Changes$/ {flush(); on = 1; next} /^#/ {flush(); on = 0; next}
  on && /^- / {flush(); item = $0; next}
  on && /^[[:space:]]+[^[:space:]]/ && item != "" {sub(/^[[:space:]]+/, " "); item = item $0; next}
  on && /^$/ {flush()}
  END {flush()}' "$ROOT/CHANGELOG.md" "$ROOT"/changelog.d/*.md)
grep -iE 'optional notes' <<<"$items" | grep -iE 'no longer[^.]*hold' | grep -iqE 'only[^.]*upgrade notes' ||
  p+="no Changes item of CHANGELOG.md or changelog.d/ says that optional notes no longer hold an automatic update, only upgrade notes do"$'\n'
expect "TC-020 every fragment of changelog.d/ passes check, and a Changes item says optional notes no longer hold an automatic update, only upgrade notes do" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
