# UC-CLCHECK-002: A check that reads the topmost section is refused

**Covers:** FR-CLCHECK-004, FR-CLCHECK-005, FR-CLCHECK-007

## Actor

Test author: the tests stage agent, or a person, who writes a changelog check in `tests/`.

## Preconditions

- The offline tests (`tests/run.sh`) include the guard against topmost-section reads.
- The repository passes the guard.

## Main flow

1. The test author writes a check in a `tests/*.test.sh` or `tests/*.test.mjs` file that reads the first `## ` section of the repository's `CHANGELOG.md` by position (for example `awk '/^## / {n++} n == 1'`).
2. The test author runs `tests/run.sh`.
3. The guard scans the changelog checks in `tests/` and finds the topmost-section read.
4. The suite fails. The output names the file and the line of the check.
5. The test author changes the check to read the section of the version its change belongs to (`## <version>`, matched exactly), the sections above a named released version, or the whole file.
6. The test author runs `tests/run.sh` again. The guard passes, silently, and the suite passes.

## Alternative and error flows

- **3a. The check selects its section by version heading, reads the sections above a named version, or searches the whole file:** the guard does not flag it.
- **3b. The file builds its own temporary `CHANGELOG.md` and reads that:** it is a fixture, not a changelog check, and the guard does not flag it.
- **3c. Several checks read the topmost section:** the output names the file and the line of each.

## Postconditions

- No changelog check in `tests/` reads the topmost section of `CHANGELOG.md`.
- The author knows which check to fix and where it is.
