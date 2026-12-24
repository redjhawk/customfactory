# UC-REPAIRCOMP-003 A one-way fix is left to the owner

**Covers:** FR-REPAIRCOMP-008, FR-REPAIRCOMP-009, FR-REPAIRCOMP-010

## Actor

Supervisor; repair; owner.

## Preconditions

- `FACTORY_COMPONENTS` declares `server=server/` and `agent=agent/`; `FACTORY_ONE_WAY_PATHS` is `^agent/`.
- An `agent` issue stopped `blocked-env` because of a bug in `agent/tests/run.sh`.

## Main flow

1. The supervisor starts a repair; the agent edits `agent/tests/run.sh` and runs `agent`'s commands (UC-REPAIRCOMP-001).
2. The `agent` suite passes.
3. The repair finds that a changed path matches `FACTORY_ONE_WAY_PATHS`: the fix is a one-way repair.
4. The repair pushes the fix and opens its pull request, and does not merge it.
5. The pull request's description lists each one-way change with whether it matched by path or by content, and says that a human merges it.
6. The issue gets one comment that links the pull request, lists the one-way changes and says that merging it resumes the issue at the stage where it stopped. Its stage label becomes `factory:needs-human`. No relaunch comment is posted.
7. The queue goes on with other issues.

## Alternative and error flows

- **A1, the match is by content:** a fix that adds the word `token` in `server/src/` code, with `FACTORY_ONE_WAY_PATTERN` containing `token`, takes the same flow; the pull request lists the path as matched by content.
- **A2, the fix also changes a sensitive path outside `.factory/local/`** (for example `.github/workflows/ci.yml`): the fix is refused and never committed, one-way or not, as today.
- **A3, the suite fails:** nothing is opened as a one-way pull request; the repair fails as today.

## Postconditions

- A pull request is open and not merged; the issue is `factory:needs-human` with its link.
- The factory neither relaunches nor repairs the issue meanwhile.
