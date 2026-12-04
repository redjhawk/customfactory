# UC-TESTSUITE-003: Run an evaluation on a throw-away repository

## Actor

Developer running an evaluation from `evals/`.

## Preconditions

- An evaluation fixture builds a throw-away repository and runs the factory in it.
- `FACTORY_HOME` may be set in the calling environment.

## Main flow

1. The actor starts the evaluation.
2. The fixture builds the throw-away repository.
3. The factory run in it loads that repository's own factory configuration, not the one of the caller's `FACTORY_HOME`.
4. The evaluation proceeds and reports its results.

## Alternative and error flows

- A1. The evaluation sets `FACTORY_HOME` on purpose for the agent under test: it keeps doing so, and the agent sees that value.

## Postconditions

- The evaluation outcome does not depend on a stray `FACTORY_HOME` of the caller.

## Covers

FR-TESTSUITE-004
