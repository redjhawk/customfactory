# Test problem: #154 TC-012 needs a change to the locked file `tests/run.sh`

**Locked test:** `tests/static.test.sh`, case `#154 TC-012 tests/run.sh runs the offline tests of the interview, tests/interview.test.sh`. It greps the `for t in ...` line of `tests/run.sh` for `tests/interview.test.sh`.

**Why the implementation cannot make it pass:** `tests/run.sh` is a locked file. `.factory/config.sh` sets `FACTORY_LOCKED_EXTRA=("tests/run.sh")`, and the TDD red commit 49f3899 hashed it into `tests.lock` with its current content, which does not list `tests/interview.test.sh`. `gate_green` checks every hash in `tests.lock` (`sha256sum -c`). If the implementation adds the entry, the gate reports "locked tests were modified by the implementation". If it does not, TC-012 fails. No implementation passes both.

The technical specification ("Files to change (issue #154)") assigns the `tests/run.sh` entry to the implementation stage, on the belief that `tests/run.sh` "does not match the locked test-file pattern". It does not match the pattern, but `FACTORY_LOCKED_EXTRA` still locks it.

Without the entry, `tests/run.sh` (the project's suite) also never runs `tests/interview.test.sh`, so TC-001 to TC-017 would not be part of the suite the green gate runs.

**Fix (tests stage):** add `tests/interview.test.sh` to the `for t in ...` list of `tests/run.sh` in the TDD red commit, so the lock includes it. Then correct the sentence in `docs/specifications/request-preparation/technical.md` ("the implementation stage adds the `run.sh` entry") to say the tests stage adds it, because `tests/run.sh` is in `FACTORY_LOCKED_EXTRA`.
