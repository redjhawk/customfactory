# UC-REPAIRCOMP-002 An issue without a component is repaired in the shared paths only

**Covers:** FR-REPAIRCOMP-004, FR-REPAIRCOMP-005, FR-REPAIRCOMP-006

## Actor

Supervisor; repair agent; owner (reads the give-up comment).

## Preconditions

- `FACTORY_COMPONENTS` declares `server=server/` and `agent=agent/`.
- An issue stopped at `spec` with `blocked-env`: its work branch records no component (or has none, or records several, or records a component no longer declared).

## Main flow

1. The supervisor starts a repair for the issue.
2. The repair finds no single declared component for the issue and uses no component's settings.
3. The agent's run context says that no component is bound to the issue and lists the paths it may edit: the shared repair paths (`.factory/local/`, the documentation root, the API contract when configured, its context folder). It may run no component's commands.
4. The agent fixes a file under `.factory/local/`.
5. The repair's check runs the suite of every declared component in the order of `FACTORY_COMPONENTS`, each with its own settings, and all pass.
6. The fix is merged and the issue is relaunched.

## Alternative and error flows

- **A1, the fix is in component code (`server/`):** the agent cannot edit it and answers `cannot-fix`; its summary says that the fix is in component code, naming the files when it knows them. The give-up comment on the issue shows that summary.
- **A2, one component's suite fails at step 5:** the fix is not merged; the check's output names the failing suite.

## Postconditions

- No file outside the shared repair paths was changed.
- A merged fix passed every component's suite.
