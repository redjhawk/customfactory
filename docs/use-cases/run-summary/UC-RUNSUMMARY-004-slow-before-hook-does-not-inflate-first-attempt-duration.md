# UC-RUNSUMMARY-004: A slow before hook does not inflate the duration of a first attempt

**Covers:** FR-RUNSUMMARY-004, FR-RUNSUMMARY-013

## Actor

Owner.

## Preconditions

- The project defines a slow `hook_before_tests` (for example one that starts services and takes 3 minutes).
- A factory run of one issue in GitHub Actions reaches the `tests` stage.

## Main flow

1. The run starts the `tests` stage and runs its before hook, which takes 3 minutes.
2. The `tests` agent runs and its gate passes; this takes 4 minutes from the agent's start to the end of the gate.
3. The owner opens the run's summary page and reads the row `tests · 1 · 1 · ✅ · 4m`, not `7m`.
4. The owner reads `✅ tests (4m)` in the progress comment of the issue.
5. The owner opens the log group of `tests` attempt 1 and finds the before hook's output in it.

## Alternative and error flows

- **2a. The gate fails and a retry passes:** the retry does not run the before hook. Attempt 1 (`tests · 1 · 1 · ❌ gate failed · 3m`) and attempt 2 (`tests · 2 · 1 · ✅ · 5m`) are measured the same way and can be compared.
- **1a. The stage has no before hook:** the duration is unchanged.
- **5a. The before hook fails:** the stage stops as it did before this change; the hook's output is in the stage's log group and no time of the hook is counted in a duration.

## Postconditions

- The duration of every attempt, first or retry, runs from the start of the stage's agent to the end of its gate. The before hook's time is in no duration; its output stays in the attempt's log group.
