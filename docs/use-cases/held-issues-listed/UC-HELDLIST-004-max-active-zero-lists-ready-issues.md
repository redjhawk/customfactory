# UC-HELDLIST-004: `FACTORY_MAX_ACTIVE=0` lists the ready issues

**Covers:** FR-HELDLIST-001, FR-HELDLIST-004, FR-HELDLIST-011

## Actor

Owner.

## Preconditions

- `FACTORY_MAX_ACTIVE=0`, so no place is ever free.
- #30 is ready.

## Main flow

1. The supervisor runs a pass.
2. The line of #30 reads `#30	not launched	no free place`.
3. Nothing is launched.

## Alternative and error flows

- **2a. Usage limit awaited:** the line of #30 reads `waiting for the usage limit`.

## Postconditions

- The owner sees that the setting, not the issue, keeps #30 from starting.
