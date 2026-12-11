# UC-PROGRESS-003: A relaunched run edits the same comment and keeps earlier links

**Covers:** FR-PROGRESS-002, FR-PROGRESS-013

## Actor

Owner.

## Preconditions

- A run stopped for a usage limit in `implement`; the progress comment shows `❌ implement` with `usage limit`, and the earlier stages `✅` linked to that run.

## Main flow

1. The next day the run is relaunched, by the supervisor or by hand.
2. The factory finds the existing progress comment and edits it; it posts no second one.
3. `implement` shows `🔄` again, with its attempt and round.
4. The stages that passed in the first run still link to the first run.
5. `implement` and the stages after it link to the new run as they run.

## Alternative and error flows

- **2a. The progress comment was deleted:** the factory posts a new one, which is from then on the issue's progress comment.
- **3a. The owner moved the stage back by hand:** see UC-PROGRESS-004.

## Postconditions

- One progress comment; each stage line links to the run that ran it.
