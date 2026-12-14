# Locked test runner misses this change's tests (blocking finding R3-01)

Locked file: `tests/run.sh`. It is locked through `FACTORY_LOCKED_EXTRA=("tests/run.sh")` in `.factory/config.sh:30`, and the TDD red commit b5ae10d records its hash in `tests.lock` (`bb0be826…  tests/run.sh`). That hash is the version on main.

Problem: R3-01 is right that `tests/run.sh`, which CI and the release gate run, has to run this change's tests. But the triage note says "tests/run.sh does not match the locked test-file pattern, so the developer can fix it", and that is wrong. `gate_green` checks every file in the red commit's `tests.lock` with `sha256sum -c` (core/bin/gates.sh:161) and refuses any change to `tests.lock` itself (gates.sh:162). If the developer edits `tests/run.sh`, the green gate fails with "locked tests were modified by the implementation". The developer stage cannot fix this finding.

Fix needed in the tests stage: restore the round-2 `tests/run.sh` (as in commit 67a8f8f), then lock it again in the red commit:

- `unset -v FACTORY_HOME FACTORY_EVENT FACTORY_LABEL`, with the comment saying that the event that started a factory run (FACTORY_EVENT) and a project's FACTORY_LABEL must not leak into the tests either.
- Add `tests/ai-requests.test.sh tests/launch-without-label.test.sh` to the explicit loop at tests/run.sh:18.

No implementation change is needed for R3-01. Development made no code change in this round, and `tests/run.sh` is unchanged from the red commit.
