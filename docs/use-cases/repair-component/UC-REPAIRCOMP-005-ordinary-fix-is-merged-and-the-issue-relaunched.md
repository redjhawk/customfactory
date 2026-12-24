# UC-REPAIRCOMP-005 A fix that is not one-way is merged and the issue relaunched

**Covers:** FR-REPAIRCOMP-011, FR-REPAIRCOMP-012

## Actor

Supervisor; repair.

## Preconditions

- `FACTORY_COMPONENTS` declares `server=server/` and `agent=agent/`; `FACTORY_ONE_WAY_PATHS` is `^agent/`.
- A `server` issue stopped on a failed gate.

## Main flow

1. The supervisor starts a repair; the agent fixes `server/tests/x.rs`.
2. The `server` suite passes.
3. No changed path matches `FACTORY_ONE_WAY_PATHS` and the diff does not match `FACTORY_ONE_WAY_PATTERN`.
4. The repair merges the fix and relaunches the issue, as today.

## Alternative and error flows

- **A1, the fix changes a sensitive path outside `.factory/local/`** (such as `.github/workflows/ci.yml`): it is refused whatever the component and never committed.

## Postconditions

- The fix is on the base branch and the issue is running again.
