# Issue #79 A pull request check that could not run sends the change back to implementation and stops it as a dependency

## What happens

On #64 (PR #74) the factory returned the change to `implement` three times for a failing `evals` check that was never a failure of the change, and then stopped it as `factory:needs-human` with reason `dependency`:

1. The check was **cancelled** (a newer push, or the owner cancelling runs). The factory counted it as failed.
2. The check ended with **exit code 2** of `evals/run.sh`: every agent hit the Claude 5-hour usage limit (`INFRA: … stopped by the Claude usage limit`). By the harness's contract that is not a failure of the text, but the factory counted it as one.
3. The log the factory copied into `blocking.md` was **empty** both times, so the developer had nothing to act on and reported a `dependency` (a download) instead.

## Expected

- A cancelled check is not a failure: wait for or re-run it.
- A check that fails because of the account's usage limit stops the run as `waiting-limit` (as stages already do) and re-runs the check after the reset, instead of returning the change to implementation.
- When the failing check's log cannot be read, the stop says so (and links the run) instead of sending an empty log to the developer.

## Acceptance criteria

- A cancelled check, a usage-limit failure and an unreadable log never return the change to `implement`.
- A real failure of the change still returns it to `implement`, with the log.

## Comments by trusted authors

### redjhawk at 2026-12-12T07:20:12Z

The `evals` check of PR #95 failed on the Claude usage limit (every scenario `INFRA`, exit 2), not on this change: the blocking finding's empty log is the bug this issue fixes. Nothing in it needs fixing. The other two causes of the stop are gone: `bash tests/*` is allowed since v0.11.2, and the sandbox failure of `tests/install.test.sh` was fixed on `main`. Resume at `implement`: merge `main`, finish the change, and let the checks run again.

### redjhawk at 2026-12-12T08:54:14Z

Go ahead with both fixes the developer proposed, in the tests stage: give this change's TC-012 scenario an issue number no other scenario uses (62, with its own log folders and checks), and make the #76 check in `tests/static.test.sh` read the `## 0.11.2` section of `CHANGELOG.md` instead of the topmost one. Then continue.

### redjhawk at 2026-12-12T14:15:58Z

Go ahead with both fixes in the tests stage, in `tests/progress-comment.test.sh`: give TC-020's mocked failed check a job link and a readable log (a real failure), and make TC-032 read the `## 0.11.0` section of `CHANGELOG.md` instead of the topmost one. Then continue.

