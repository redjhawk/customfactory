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

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
