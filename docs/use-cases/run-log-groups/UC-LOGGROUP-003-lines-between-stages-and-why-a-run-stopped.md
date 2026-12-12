# UC-LOGGROUP-003: See what the factory printed between stages and why a run stopped

**Covers:** FR-LOGGROUP-009, FR-LOGGROUP-010, FR-LOGGROUP-011

## Actor

Owner.

## Preconditions

- A run in GitHub Actions.

## Main flow

1. The owner opens the `Factory` step.
2. The lines the factory printed outside any stage attempt (the start of the run, a skipped stage, the end of the run) appear between and around the groups, outside any group. No line printed before this change is missing.
3. On a small change, the lines saying `usecases` and `techspec` are skipped are visible without opening a group.

## Alternative and error flows

- **2a. The run stops inside a stage** (a gate failing its last attempt, questions, a blocked report, a crash): the stage's group closes first, then the line saying why the run stopped appears outside any group, so the owner sees the reason without expanding anything.
- **2b. The run stops with no stage attempt started** (an unknown stage in `state.json`): the log shows no group, only the stop line.

## Postconditions

- The owner sees the reason the run stopped, and nothing printed is lost.
