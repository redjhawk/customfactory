# UC-CLCHECK-003: A Node check that reads the topmost section over two statements is refused

**Covers:** FR-CLCHECK-009, FR-CLCHECK-010, FR-CLCHECK-005, FR-CLCHECK-007

## Actor

Test author: the tests stage agent, or a person, who writes a changelog check in a `tests/*.test.mjs` file.

## Preconditions

- The offline tests (`tests/run.sh`) include the guard against topmost-section reads.
- The repository passes the guard.

## Main flow

1. The test author writes a Node check that reads the changelog into a variable on one line (`const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');`) and takes its topmost section by position on a later line (`const top = text.split(/^## /m)[1];`, or a split into a variable that a following line indexes).
2. The test author runs `tests/run.sh`.
3. The guard recognises the variable as the text of `CHANGELOG.md` and the later line as a topmost-section read.
4. The suite fails. The output names the file and the later line, not the line that reads the file.
5. The test author changes the check to select the section by its version heading, to read the sections above a named released version, or to search the whole text.
6. The test author runs `tests/run.sh` again. The guard passes, silently, and the suite passes.

## Alternative and error flows

- **3a. The same variable is split and searched for `## <version>` by its heading, read above a named version, or searched whole:** the guard does not flag it.
- **3b. The split is assigned to a second variable and a later line indexes it (`sections[1]`):** the guard names the indexing line.
- **3c. The variable is assigned from a file other than `CHANGELOG.md`, or from a temporary fixture changelog the test builds:** the guard does not flag it.

## Postconditions

- No changelog check in `tests/` reads the topmost section of `CHANGELOG.md`, in one statement or over two.
- The documented known limit of the guard no longer lists the two-statement Node read.
- The author knows which line to fix.
