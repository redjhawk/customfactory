# Locked test problem: `tests/checks.test.sh`, TC-016 "a real failure interrupts the sequence"

## The check fails although the behaviour is there

`back_to_impl` (`tests/checks.test.sh:128`) is:

```bash
back_to_impl() { git log "ai-dev/issue-$1" --format=%s | grep -qF 'the checks of #12 fail, back to implementation'; }
```

The test file runs under `set -euo pipefail`. `grep -q` exits at the first match, and git flushes its output after
every commit when it writes to a pipe, so `git log` gets SIGPIPE on its next write and exits with 141. With
`pipefail` the pipeline then fails although the commit is there. This happens as soon as the matching commit is not
near the end of the output: it passes with the 5 commits of TC-001/TC-002, and fails every time with the 8 commits of
TC-016 (init, factory, the change, three usage-limit stops, the return).

Measured inside the factory run of TC-016, right after the return commit, on branch `ai-dev/issue-116`:

```
chore(factory): the checks of #12 fail, back to implementation   <- top commit
chore(factory): stop at merge (usage-limit)
chore(factory): stop at merge (usage-limit)
chore(factory): stop at merge (usage-limit)
git log ai-dev/issue-116 --format=%s | grep -qF '...back to implementation'  ->  status 141, PIPESTATUS 141 0 (5 of 5 tries)
git log ai-dev/issue-116 --format=%s | wc -l                                  ->  8
```

The same measurement gives status 141 on issues 10, 26 and 132 (7 to 14 commits) and 0 on issues 101 and 102
(5 commits). The gate classified the check as `real`, wrote `blocking.md` and committed the return to implementation
as the specification asks (FR-CHECKS-010, TS-CHECKS-003); only the assertion fails.

The implementation cannot avoid it: the three usage-limit stops before the real failure are what TC-016 tests, and
each one must commit the run state (the stop counter, FR-CHECKS-007; `stop_for_user` checkpoints).

## Fix

Make `back_to_impl` read the whole output, for example:

```bash
back_to_impl() { git log "ai-dev/issue-$1" --format=%s | grep -F 'the checks of #12 fail, back to implementation' >/dev/null; }
```

or `[ "$(back_to_impl_count "$1")" -ge 1 ]`. `labelled` and `stop_reason` read a file directly; `says` pipes
`awk` (which writes its short output at once) into `grep -q` and passes here, but the same rewrite would make it
safe too.
