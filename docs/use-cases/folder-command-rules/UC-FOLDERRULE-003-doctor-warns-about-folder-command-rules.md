# UC-FOLDERRULE-003: `factory doctor` warns about folder command rules

**Covers:** FR-FOLDERRULE-009, FR-FOLDERRULE-010, FR-FOLDERRULE-011

## Actor

Owner.

## Preconditions

- `.factory/config.sh` holds a folder command rule in the effective `FACTORY_CODE_COMMANDS` or `FACTORY_VERIFY_COMMANDS`, at top level or in a declared component.

## Main flow

1. The owner runs `factory doctor`.
2. The factory runs its usual checks.
3. For each folder command rule, it prints a warning that names the setting, the rule and the working form to write instead (for example `FACTORY_CODE_COMMANDS`, `Bash(bash tests/:*)`, `Bash(bash tests/*)`). For a component's rule the warning also names the component.
4. The warnings do not change the exit status.
5. The owner runs `factory update` (UC-FOLDERRULE-001) and runs `factory doctor` again: no such warning appears.

## Alternative and error flows

- **3a. No folder command rule** (for example only `Bash(cargo test:*)`): no such warning.

## Postconditions

- The owner knows which rules to fix, or that none needs fixing.
- The exit status is the same as without the warnings.
