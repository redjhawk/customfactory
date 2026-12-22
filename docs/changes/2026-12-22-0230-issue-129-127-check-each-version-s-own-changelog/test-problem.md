# Test problem: `tests/run.sh` is locked without the guard step (TC-011)

`tests/run.sh` is locked (`FACTORY_LOCKED_EXTRA=("tests/run.sh")` in `.factory/config.sh`; listed in `tests.lock`), so the implementation cannot edit it. The TDD red commit changed it to list `tests/changelog-checks.test.sh` and honour `FACTORY_NESTED_RUN`, but did not add the guard step the technical specification asks for (`### tests/run.sh`, first bullet):

```bash
echo "== changelog guard"; bash tests/changelog-guard.sh || rc=1
```

after the loop over the listed tests and before the `== supervisor` line.

Without that line, TC-011 in `tests/changelog-checks.test.sh` cannot pass whatever the implementation does:

- "a new tests/zz-topmost.test.sh, not listed in run.sh, ... tests/run.sh fails naming zz-topmost.test.sh:5": nothing in the locked `run.sh` runs the guard or the unlisted file, so `run.sh` exits 0 and prints no `zz-topmost.test.sh:5`.
- "once line 5 reads ## 0.11.2 by its heading, the guard prints nothing and tests/run.sh exits 0": it requires a `== changelog guard` line in the output of `run.sh`, which the locked `run.sh` never prints.

Fix in the tests stage: add the line above to `tests/run.sh` (between `done` and `echo "== supervisor"`), and lock it again.

The implementation is otherwise in place: `tests/changelog-guard.sh` (the guard), the `CHANGELOG.md` 1.3.2 entry and `core/VERSION` 1.3.2. With it, TC-001 to TC-009, TC-012 (once the entry was written) and TC-013, TC-014 of `tests/changelog-checks.test.sh` pass, the guard passes on the repository's `tests/`, and `static`, `ai-requests`, `install`, `gates`, `e2e`, `folder-rules`, `testing-rules`, `priority-migration` and `priority-migration-docs` pass.

A side note for the tests stage: in one run, TC-010's nested `tests/run.sh` (on a copy taken before the changelog entry and version were written) exited 1, and `failures` shows only lines matching `error` (`ok … without error`) before its `head -40` cut, so the failing test is not visible in the report. A `FAIL`-first filter (e.g. `grep -E 'FAIL|not ok|^ *[0-9]+ passed, [1-9]'` before the broader matches) would name it.
