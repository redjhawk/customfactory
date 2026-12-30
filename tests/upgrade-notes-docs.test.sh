#!/usr/bin/env bash
# Optional notes are separate from upgrade notes, and only upgrade notes hold an automatic update (#253): the
# documents that tell maintainers how to write a fragment and owners how an update is held say so, and the change
# leaves the local prompts it may not edit as a manual follow-up. Offline: reads the files of this repository.
set -uo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
# shellcheck disable=SC2001 # indents every line
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"${problems%$'\n'}"; fi; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# The text helpers: one sentence, or one paragraph, of a file matches every pattern (case-insensitive); the
# order of three heading lines inside one fenced block.
JS=$WORK/text.mjs
cat >"$JS" <<'EOF'
import { readFileSync } from 'node:fs';
const [mode, file, ...args] = process.argv.slice(2);
const raw = readFileSync(file, 'utf8');
const all = (s, pats) => pats.every((p) => new RegExp(p, 'i').test(s));
if (mode === 'sentence') {
  const text = raw.replace(/\s+/g, ' ');
  process.exit(text.split(/(?<=[.!?])\s+(?=[A-Z`*(])/).some((s) => all(s, args)) ? 0 : 1);
}
if (mode === 'para') {
  const paras = raw.split(/\n\s*\n/).map((p) => p.replace(/\s+/g, ' '));
  process.exit(paras.some((p) => all(p, args)) ? 0 : 1);
}
if (mode === 'block-order') {
  // some fenced block has a line of each heading, in this order (indentation allowed)
  const blocks = raw.split(/^\s*```.*$/m).filter((_, i) => i % 2 === 1);
  const at = (lines, h) => lines.findIndex((l) => l.trim() === h);
  const found = blocks.some((b) => {
    const lines = b.split('\n');
    const idx = args.map((h) => at(lines, h));
    return idx.every((i) => i >= 0) && idx.every((i, k) => k === 0 || idx[k - 1] < i);
  });
  process.exit(found ? 0 : 1);
}
process.exit(2);
EOF
sentence() { node "$JS" sentence "$@"; }
para() { node "$JS" para "$@"; }
block_order() { node "$JS" block-order "$@"; }

DOCS=(changelog.d/README.md docs/RELEASING.md)

echo "the two kinds of notes, in the fragment and release documents"
p=""
for f in "${DOCS[@]}"; do
  [ -f "$f" ] || { p+="$f is missing"$'\n'; continue; }
  sentence "$f" 'upgrade notes' 'must' ||
    p+="$f: no sentence says that upgrade notes are what a project must do"$'\n'
  sentence "$f" 'optional notes' '(may|should know)' ||
    p+="$f: no sentence says that optional notes are what a project may do or should know"$'\n'
  sentence "$f" 'works? as before' 'optional note' ||
    p+="$f: no sentence says that when the release works as before without the action, it is an optional note"$'\n'
  sentence "$f" 'only[^.]*upgrade notes' 'hold' 'automatic' ||
    p+="$f: no sentence says that only upgrade notes hold an automatic update"$'\n'
  para "$f" 'update itself' 'workflow file' '(not|never|did ?n.t)[^.]*edit' '(no upgrade note|not an upgrade note|not something)' ||
    p+="$f: no paragraph says that a change the update itself makes (a replaced workflow file the project did not edit) is not an owner action"$'\n'
done
expect "TC-016 changelog.d/README.md and docs/RELEASING.md define upgrade and optional notes, how to choose, that only upgrade notes hold, and the replaced workflow file example" "$p"

p=""
for f in "${DOCS[@]}"; do
  [ -f "$f" ] || { p+="$f is missing"$'\n'; continue; }
  block_order "$f" '### Upgrade notes' '### Optional notes' '### Changes' ||
    p+="$f: no template shows '### Optional notes' between '### Upgrade notes' and '### Changes'"$'\n'
done
sentence docs/RELEASING.md 'apply' 'upgrade notes[^.]*optional notes[^.]*changes' ||
  p+="docs/RELEASING.md: the description of apply does not say upgrade notes, then optional notes, then changes"$'\n'
expect "TC-017 the templates put '### Optional notes' between '### Upgrade notes' and '### Changes', and RELEASING.md's apply writes them in that order" "$p"

echo "what holds an automatic update, for the owner"
p=""
f=core/docs/UPDATING.md
sentence "$f" 'auto' 'only[^.]*upgrade notes' 'hold' ||
  p+="$f: no sentence says that with FACTORY_UPDATES=auto only upgrade notes hold an update"$'\n'
sentence "$f" 'optional notes' '(pull request|PR)' 'notice' 'heading' ||
  p+="$f: no sentence says that optional notes appear in the update pull request and its notice under their own heading"$'\n'
UPD=templates/github/workflows/factory-update.yml
awk '/^#/ { sub(/^# ?/, ""); print; next } { exit }' "$UPD" >"$WORK/header.txt"
sentence "$WORK/header.txt" 'only[^.]*upgrade notes' 'not[^.]*optional notes' 'hold' 'automatic' ||
  p+="the leading comment of $UPD has no sentence saying that only upgrade notes, not optional notes, hold an automatic update"$'\n'
expect "TC-018 UPDATING.md says only upgrade notes hold with auto and where optional notes appear; the workflow header says it in one sentence" "$p"

echo "the manual follow-up of the local prompts"
p=""
mapfile -t fus < <(compgen -G 'docs/changes/*-issue-253-*/follow-up.md' || true)
if [ "${#fus[@]}" -ne 1 ]; then
  p+="the change folder of #253 has ${#fus[@]} follow-up.md files, not one"$'\n'
else
  fu=${fus[0]}
  grep -qF '.factory/local/prompts/implement.md' "$fu" || p+="$fu does not name .factory/local/prompts/implement.md"$'\n'
  grep -qF '.factory/local/prompts/review-spec.md' "$fu" || p+="$fu does not name .factory/local/prompts/review-spec.md"$'\n'
  sentence "$fu" '### Upgrade notes' '(only|must)' ||
    p+="$fu: no sentence keeps '### Upgrade notes' for what a project must do"$'\n'
  sentence "$fu" '### Optional notes' '(may|should know)' ||
    p+="$fu: no sentence gives '### Optional notes' for what a project may do or should know"$'\n'
  sentence "$fu" 'review' '(check|verif)' 'upgrade note' ||
    p+="$fu: no sentence asks the reviewer to check that a required action is an upgrade note"$'\n'
fi
# Each commit of #253 is compared with its first parent. A commit without a parent here (the root, or the boundary of
# a shallow clone such as CI's) is skipped: a path-limited log would list it for every file it holds.
LOCKED=(.factory/local/prompts/implement.md .factory/local/prompts/review-spec.md .github/workflows/factory-update.yml)
touched=""
while read -r c parent _; do
  if [ -z "$parent" ] || ! git cat-file -e "$parent^{commit}" 2>/dev/null; then continue; fi
  files=$(git diff --name-only "$parent" "$c" -- "${LOCKED[@]}" 2>&1)
  [ -z "$files" ] || touched+="${c:0:7}: ${files//$'\n'/ }"$'\n'
done < <(git log -E --grep='#253([^0-9]|$)' --format='%H %P')
[ -z "$touched" ] || p+="a commit of #253 edits a path the code stages may not edit: $touched"
expect "TC-019 follow-up.md names the two local prompts and what to change in them, and the change leaves them and .github/workflows/factory-update.yml untouched" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
