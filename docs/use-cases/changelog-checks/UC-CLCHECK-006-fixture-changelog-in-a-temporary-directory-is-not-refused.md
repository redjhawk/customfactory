# UC-CLCHECK-006: A fixture changelog built in a temporary directory is not refused

**Covers:** FR-CLCHECK-015, FR-CLCHECK-016, FR-CLCHECK-017, FR-CLCHECK-006

## Actor

Test author: the tests stage agent, or a person, who writes a Node test that builds its own `CHANGELOG.md` fixture.

## Preconditions

- The offline tests (`tests/run.sh`) include the guard against topmost-section reads.
- The repository passes the guard.

## Main flow

1. The test author writes a `tests/*.test.mjs` test that creates a temporary directory, writes a fixture `CHANGELOG.md` in it, reads it back into a variable and takes its topmost section by position (`text.split(/^## /m)[1]`).
2. The test author creates the directory in one of these forms:
   - wrapped: `const dir = realpathSync(mkdtempSync(...))`, or `await fs.mkdtemp(...)`;
   - declared first and assigned on a later line: `let dir; beforeEach(() => { dir = mkdtempSync(...) })`;
   - `tmpdir()` or `os.tmpdir()` as the first argument of `join(...)` or `resolve(...)`.
3. The test author runs `tests/run.sh`.
4. The guard recognises the directory as temporary, so the variable is a fixture text and not the text of the repository `CHANGELOG.md`.
5. The guard passes, silently, and the suite passes.

## Alternative and error flows

- **4a. The read's first path argument is any other variable or a literal (`join(root, 'CHANGELOG.md')`), or the path is a `new URL(...)`:** the guard fails and names the file and the indexing line, as in UC-CLCHECK-005.
- **4b. The file mentions `mkdtempSync`, `mkdtemp` or `tmpdir` only in an `import` line:** nothing there is a temporary directory; the guard fails on a topmost-section read of a repository changelog read.
- **4c. The directory variable is assigned on a line after the read, or in another file:** it is not a temporary directory at the read; the guard fails.

## Postconditions

- A Node test may take the topmost section of a fixture changelog it built in a temporary directory, in any of the forms above.
- A read of the repository `CHANGELOG.md` is still refused.
- The guard passes on the repository as merged, including `tests/supervisor.test.mjs`.
- The guard's description in `technical.md` (pattern 6) and the header of `tests/changelog-guard.sh` name these forms, and the change has the fragment `changelog.d/255.md`.
