# UC-CLCHECK-007: Widening the temporary-directory detection too far breaks the offline tests

**Covers:** FR-CLCHECK-016, FR-CLCHECK-018, FR-CLCHECK-019

## Actor

Maintainer: a person or an agent who changes how `tests/changelog-guard.sh` recognises a temporary directory (for example as a follow-up to FR-CLCHECK-015).

## Preconditions

- `tests/changelog-checks.test.sh` holds the two cases of FR-CLCHECK-018.
- The guard refuses a Node read of the repository `CHANGELOG.md` whose topmost section is taken by position.

## Main flow

1. The maintainer widens the temporary-directory detection of the guard.
2. The maintainer runs `tests/run.sh`, or `bash tests/changelog-checks.test.sh`.
3. Case (a) builds a fixture `tests/*.test.mjs` that begins with `import { mkdtempSync, readFileSync } from 'node:fs';`, assigns no directory, reads `join(root, 'CHANGELOG.md')` into `text` and takes `text.split(/^## /m)[1]`.
4. Case (b) builds the same file with an unused `const dir = mkdtempSync(join(tmpdir(), 'x-'));` before the read.
5. The guard fails on each fixture and prints exactly one report line, naming the fixture and the line with the topmost split, not the import or the read line.
6. Both cases pass and so does the suite; the maintainer's widening keeps the refusal.

## Alternative and error flows

- **5a. The widened detection exempts a fixture (the import line or the unused `dir` makes the guard pass):** the case fails with its message, the suite fails, and the maintainer narrows the detection again.
- **5b. The guard reports a different line, or more than one line:** the case fails the same way.

## Postconditions

- A guard that exempts a real read of the repository changelog because of an `import` line or an unrelated `mkdtempSync` call cannot be merged unnoticed.
- The change adds tests only; the guard and every other test stay as they are, its only other file is the `Step: patch` fragment `changelog.d/256.md`, and `tests/run.sh` passes (FR-CLCHECK-019, see UC-CLCHECK-008).
