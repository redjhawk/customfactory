# UC-REPAIRCOMP-007 A repair in a flat configuration is unchanged

**Covers:** FR-REPAIRCOMP-007

## Actor

Supervisor; repair agent.

## Preconditions

- `FACTORY_COMPONENTS` is not declared.
- An issue stopped on a technical stop.

## Main flow

1. The supervisor starts a repair.
2. The agent gets the flat configuration's `FACTORY_CODE_PATHS` and `FACTORY_CODE_COMMANDS`, plus the shared repair paths, as before this change.
3. The check runs the project's suite as before.
4. A passing fix that is not one-way is merged and the issue relaunched; a one-way fix waits for the owner (UC-REPAIRCOMP-003).

## Alternative and error flows

- **A1, the suite fails:** the fix is not merged, as today.

## Postconditions

- Permissions, commands and suite are those of the flat configuration.
