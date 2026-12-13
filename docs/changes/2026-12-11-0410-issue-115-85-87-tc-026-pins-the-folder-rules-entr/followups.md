# Follow-ups of #115

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem.** `tests/static.test.sh:231` and `:254` use `[ -n "$p" ] && grep -qF 0.10.0 <<<"$

**Problem.** `tests/static.test.sh:231` and `:254` use `[ -n "$p" ] && grep -qF 0.10.0 <<<"$p" && p="" || p="..."`. It is correct, but it looks like a bug.

**Suggested work.** Use an explicit `if [ -n "$p" ] && grep -qF 0.10.0 <<<"$p"; then p=""; else p="..."; fi`, or a small helper that both TC-028 and TC-029 call.

## R1-02 Problem.** `tests/static.test.sh:177` stores `tc026` only so the TC-031 block at lines 268

**Problem.** `tests/static.test.sh:177` stores `tc026` only so the TC-031 block at lines 268-272 can repeat TC-026's result and the `$FAILS` count. The file's exit status (line 275) already is the TC-031 check.

**Suggested work.** Drop the `tc026` variable and the in-file TC-031 block. Let the run of `bash tests/static.test.sh` (exit 0, no FAIL line) stand as TC-031.

## R1-03 Problem.** The heading condition in `changelog_section` at `tests/static.test.sh:170` uses

**Problem.** The heading condition in `changelog_section` at `tests/static.test.sh:170` uses index/length/substr and is hard to read.

**Suggested work.** Replace it with `awk -v h="## $2" '/^## / {on = ($0 == h || index($0, h " ") == 1)} on' "$1"`. The behaviour stays the same.

## R1-04 Problem.** `tests/static.test.sh:180` creates `tmp=$(mktemp -d)` and removes it only at li

**Problem.** `tests/static.test.sh:180` creates `tmp=$(mktemp -d)` and removes it only at line 256. The other test files (for example `tests/gates.test.sh:8`) use `trap 'rm -rf "$WORK"' EXIT`.

**Suggested work.** Add `trap 'rm -rf "$tmp"' EXIT` right after the `mktemp`, and drop the explicit `rm -rf`.

## R1-05 Problem.** About 70 lines of fixture changelogs sit in the middle of `tests/static.test.sh

**Problem.** About 70 lines of fixture changelogs sit in the middle of `tests/static.test.sh` (lines 181-252), so the static checks are harder to scan.

**Suggested work.** Move the fixtures to a helper near the end of the file, or build them from a few lines with a small writer function. Keep every decoy that TC-027 to TC-029 depend on.
