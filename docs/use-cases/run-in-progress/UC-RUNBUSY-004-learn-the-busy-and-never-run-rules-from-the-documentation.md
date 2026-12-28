# UC-RUNBUSY-004 Learn the busy and never-run rules from the documentation

**Covers:** FR-RUNBUSY-009

## Actor

Owner.

## Preconditions

- The owner saw an issue shown as busy while a newer run was cancelled, or wants to know why the supervisor skipped a cancelled run.

## Main flow

1. The owner opens `core/docs/WORKFLOW.md`, section *Supervisor*.
2. It says that a run cancelled before its job ran any step (waiting in the concurrency group) counts as never run.
3. It says that an issue with a run in progress is in development whatever newer runs were cancelled.
4. The owner finds the changelog fragment in `changelog.d/` describing the change for the next release.

## Alternative and error flows

- **A1, the rules are missing from the section:** the documentation check of the change fails.

## Postconditions

- The owner can explain the summary line and the count in development from the documentation.
