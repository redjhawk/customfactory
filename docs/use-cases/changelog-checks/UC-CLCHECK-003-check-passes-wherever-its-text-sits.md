# UC-CLCHECK-003: A changelog check passes wherever its text sits

**Covers:** FR-CLCHECK-009, FR-CLCHECK-010, FR-CLCHECK-011

## Actor

Maintainer of the factory, who releases a version and runs the offline tests (`tests/run.sh`).

## Preconditions

- The daily release moved the entry of a `changelog.d/` fragment, unchanged, into `CHANGELOG.md`, near the top of a long file.
- A changelog check in `tests/` (for example TC-029 of `tests/merge-update-docs.test.sh`) looks for that entry as a line of its own.

## Main flow

1. The maintainer runs `tests/run.sh` on `main`.
2. The changelog check reads `CHANGELOG.md` and the `changelog.d/` fragments and finds its text, whether the line is among the first lines of `CHANGELOG.md`, its last line, or in a fragment.
3. The check passes. It does not fail because it stopped reading early.
4. `tests/changelog-checks.test.sh` TC-010, whose nested suite runs the same test, passes too.
5. The whole suite passes with `CHANGELOG.md` and the existing fragments unchanged. Each check asserts the same text as before.
6. The change leaves `changelog.d/230.md`, a patch fragment saying that changelog checks no longer fail when their text sits near the top of a long changelog. The next release publishes a new version after the failed v1.5.0.

## Alternative and error flows

- **2a. The text is absent from what the check reads:** the check fails, naming the text it looked for.
- **5a. Another test reads `CHANGELOG.md` in the same way (for example TC-024):** it passes on the same terms, wherever its text sits.

## Postconditions

- A changelog check never fails because its text is found early; it fails only when the text is absent.
- `main` passes the whole offline suite, so the factory is no longer blocked on #216.
- A patch fragment `changelog.d/230.md` exists for the next release.
