## A change the specification stages already made

When the whole change is an edit of the specification documents under `docs/specifications/` (a traceability line, a requirement ID, a reference between them), the earlier stages of this change have already made it, and the code stages cannot edit those files. Compare the change's commits with the base branch (`git diff`) and, when they already hold every edit the issue asks for, write `<change folder>/no-tests.md` naming the specification edits and the commit that made them. A test you add for such a change stays as a regression check next to `no-tests.md`.

## The changelog entry of a change

A change's changelog entry is its fragment, `changelog.d/<issue>.md`, until the daily release moves it into `CHANGELOG.md` and removes the file. A test of that entry reads both, so it keeps passing after the release: the text of `CHANGELOG.md` and of `changelog.d/*.md` together, never the fragment alone, and never the topmost section of `CHANGELOG.md`.

## A fix of an existing test file

When the change repairs an existing test that is itself wrong (an issue reporting that tests fail on the base branch, a technical specification listing an existing `tests/*.test.sh` among the files to change), make that edit of the existing test file in this stage, next to the new tests: the TDD red commit carries it, because the implementation stage gets every test file restored to that commit.

## A new test file

`tests/run.sh` runs every `tests/*.test.sh` it finds: a new test file named that way runs in the whole suite with no entry anywhere. Do not edit `tests/run.sh` (it is locked).
