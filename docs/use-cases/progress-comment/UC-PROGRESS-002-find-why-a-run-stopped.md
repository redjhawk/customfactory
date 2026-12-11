# UC-PROGRESS-002: Find why a run stopped from the issue

**Covers:** FR-PROGRESS-008, FR-PROGRESS-009, FR-PROGRESS-010, FR-PROGRESS-011

## Actor

Owner.

## Preconditions

- A factory run in progress on an issue with a progress comment.

## Main flow

1. A gate fails on the last attempt of the `tests` stage, and the run stops.
2. The factory edits the progress comment: `❌ tests` with the reason `gate failed`; no stage is running.
3. Under the line, a collapsed block holds the last 30 lines of the gate's output.
4. The factory then posts the stop comment as before, without changing it.
5. The owner reads the reason on the issue, expands the block to see the gate output, and opens the stage's log through its link.

## Alternative and error flows

- **2a. A blocked report** (environment, dependency, another issue, a base bug, a contract gap): `❌` with `blocked`.
- **2b. A usage limit:** `❌` with `usage limit`.
- **2c. An error, a crash, or an agent that reached its turn limit or budget:** `❌` with `error`.
- **2d. Any other stop** (questions, a declined request, too many rounds, sensitive files, a one-way door, a merge conflict and so on): `⏸` with no failure reason.
- **3a. The failure is not a gate failure:** no collapsed block.
- **5a. The owner resumes the stage:** its line becomes `🔄` again in the same section and loses its reason and block.

## Postconditions

- No stage shows as running. The stop comment is on the issue and carries the stop marker; the progress comment does not.
