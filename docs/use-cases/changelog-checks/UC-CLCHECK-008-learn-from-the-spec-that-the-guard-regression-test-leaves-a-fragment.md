# UC-CLCHECK-008: Learn from the specification that the guard regression test leaves a patch fragment

**Covers:** FR-CLCHECK-019, FR-CLCHECK-020

## Actor

Stage agent (or a person) who reads the changelog-checks specification, or the #256 test cases, to build, test or review the change of #256 or a similar tests-only change.

## Preconditions

- The change of #256 is specified (FR-CLCHECK-018, FR-CLCHECK-019).
- The `green` gate refuses a change that has no `changelog.d/` fragment.

## Main flow

1. The reader opens FR-CLCHECK-019 and its acceptance criterion in `docs/specifications/changelog-checks/functional.md`, the TC-055 row and the TS-CLCHECK-016 row in `technical.md`, or TC-055 and its coverage row in the #256 `testcases.md`.
2. Each place says that the change leaves the fragment `changelog.d/256.md` whose first line is `Step: patch`.
3. Each place says that this fragment is the change's only file outside `tests/changelog-checks.test.sh` and `docs/`.
4. Each place says that TC-055 selects the change's files by the commits whose message names #256.
5. The reader writes or reviews the change with the fragment, and the `green` gate accepts it.

## Alternative and error flows

- **3a. A document still says the change leaves no fragment (a search for "no fragment", "No `changelog.d/256.md`" or "`changelog.d/256.md` does not exist" finds it):** it contradicts FR-CLCHECK-020 and is corrected to the wording above.
- **4a. The reader runs TC-055 on a branch with no commit naming #256:** the test passes, because it finds no such commit.
- **4b. The reader runs TC-055 after the daily release has removed `changelog.d/256.md`:** the test checks nothing about the fragment.

## Postconditions

- No document of the subject asks for a #256 change without a fragment, so no stage agent writes a test or a change that the gate refuses.
- The change of #270 edits only documents under `docs/` and leaves its own `changelog.d/270.md` fragment (`Step: patch`); it changes no test and no script.
