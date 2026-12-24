# UC-TIMELIMIT-004 Learn the cancelled-run rules from the documentation

**Covers:** FR-TIMELIMIT-009

## Actor

Owner, or a maintainer reading the factory documentation.

## Preconditions

- The owner saw a cancelled run, or the summary line `cancelled by hand, waiting for the owner`, and wants to know what the supervisor does.

## Main flow

1. The reader opens `core/docs/WORKFLOW.md`, section *Supervisor and repair*.
2. The section says that a run ended by the job time limit (which GitHub reports as cancelled) is resumed like a crash.
3. It also says that a run cancelled by hand is never relaunched and shows `cancelled by hand, waiting for the owner` in the summary.
4. The release notes (the `changelog.d/` fragment) state the same change in one sentence.

## Alternative and error flows

- None.

## Postconditions

- The reader knows how to resume a run they cancelled by hand and that a timeout needs no action.

## Documentation changed

- `core/docs/WORKFLOW.md`, section *Supervisor and repair*; a `changelog.d/` fragment.
