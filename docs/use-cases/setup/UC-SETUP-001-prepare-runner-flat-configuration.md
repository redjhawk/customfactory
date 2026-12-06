# UC-SETUP-001: Prepare the runner for a flat configuration

**Covers:** FR-SETUP-001

## Actor

Workflow (its *Prepare* step), or the owner running `factory setup` by hand.

## Preconditions

- `.factory/config.sh` exists and declares no `FACTORY_COMPONENTS`.

## Main flow

1. The actor runs `factory setup`.
2. The factory loads `config.sh`.
3. The factory runs the `project_setup` of `config.sh` once.
4. The factory exits with the status of `project_setup` (0 on success).

## Alternative and error flows

- **3a. `config.sh` defines no `project_setup`:** nothing runs and the status is 0.
- **3b. `project_setup` fails:** its output is shown and `factory setup` exits with its non-zero status. The *Prepare* step fails.

## Postconditions

- The machine is prepared as `project_setup` defines, so the project's suites can run, including offline ones.
