# UC-ENVBASE-005: Learn the environment base check from the documentation

**Covers:** FR-ENVBASE-011, FR-ENVBASE-012

## Actor

Owner or maintainer.

## Preconditions

- The change is released.

## Main flow

1. The reader opens the `blocked.md` categories in `core/docs/WORKFLOW.md`.
2. The `environment` entry says that the report also runs the base check: failing there, the issue waits for a base bug; passing, it stops `blocked-env` for the supervisor's repair.
3. The reader sees in the changelog: "An environment stop whose cause also fails on the base branch opens a base bug instead of going to repair, so every issue of that component waits for one fix."

## Alternative and error flows

- None.

## Postconditions

- The reader knows what an `environment` report does, without reading the code.
