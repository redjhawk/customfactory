# UC-LAUNCH-002: The owner launches one issue on purpose

**Covers:** FR-LAUNCH-002, FR-LAUNCH-004, FR-LAUNCH-013

## Actor

Owner.

## Preconditions

- Issue #42 is open and not in the factory.
- The supervisor may be off.

## Main flow

1. The owner dispatches the `factory.yml` workflow with issue number 42 (or runs `factory run 42` on their machine).
2. A run starts on #42.
3. The run puts `factory:spec` on #42 (or the stage it resumes at).
4. The run proceeds through the stages; the pull request it opens is titled `ai-dev #42: <title>`.

## Alternative and error flows

- **1a. The supervisor is off:** this is the only way to start a run; no pass or label does it.
- **1b. The dispatch carries no issue number:** the workflow starts no run on any issue.

## Postconditions

- #42 is in the factory (open, stage label, no `factory-hold`).
- No factory label was needed or added to start the run.
