# UC-REPAIRCOMP-001 A repair works in the issue's component

**Covers:** FR-REPAIRCOMP-001, FR-REPAIRCOMP-002, FR-REPAIRCOMP-003

## Actor

Supervisor; repair agent; owner (receives the result).

## Preconditions

- `FACTORY_COMPONENTS` declares `server=server/` and `agent=agent/`, each with its own code paths, commands and tests.
- An issue's work branch records exactly one component for it (`server`), from its technical specification.
- The issue stopped on a technical stop (for example a failed gate or `blocked-env`) caused by a bug in that component's tests.
- No one-way path or pattern matches the fix.

## Main flow

1. The supervisor starts a repair for the issue.
2. The repair reads the component recorded on the issue's work branch: `server`.
3. The repair's agent may edit `server`'s code paths plus the shared repair paths, may run `server`'s commands, and is told `server`'s stack and test hint.
4. The agent fixes `server/tests/x.rs` and runs `server`'s commands.
5. The repair's check runs `server`'s suite, which passes.
6. The fix is merged and the issue is relaunched (see UC-REPAIRCOMP-005).

## Alternative and error flows

- **A1, the fix needs a file of another component (`agent/`):** the agent is not allowed to edit it nor run `agent`'s commands; it answers `cannot-fix`, and the give-up comment on the issue carries its summary.
- **A2, `server`'s suite fails after the fix:** the fix is not merged; the repair ends as a failed repair, as today.
- **A3, the fix needs a path of the defaults (`src/**`, `tests/**`) that `server` does not declare:** it is refused to the agent as in A1.

## Postconditions

- Only `server`'s code paths and the shared repair paths were editable; no other component's path or command was available.
- The fix was merged only because `server`'s suite passed.
