# Setup: technical specification

Functional specification: [functional.md](functional.md). Issue #67.

## Tiers

- **Bash scripts (`core/bin`)**: affected. See Design.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected, it does not call `factory setup`.
- **Prompts, skills, templates**: not affected. The workflow templates keep calling `factory setup` with no argument (Exclusions).
- **Persistence, migrations, API contract**: not affected (no stored data, no contract file, no schema).
- **Documentation**: `docs/MONOREPOS.md` and the header comment of `core/bin/factory` say what `setup` does; update the wording (see Files). `CHANGELOG.md` gets an entry under the next release.

## Design

`factory setup` keeps loading the configuration with `load_config`. That already gives FR-SETUP-008: with components declared it runs `check_components` and dies with the shared message before any `project_setup` can run. It also discards a top-level `project_setup` (Exclusions).

A new function in `core/bin/lib.sh`, `setup_project`, does the work:

- **Flat** (`components_declared` false): call `project_setup` directly, so its output and status pass through (FR-SETUP-001). `component_defaults` already defines an empty `project_setup`.
- **Components**: for each name of `component_names` (declaration order), print `==> setup: <name>` (FR-SETUP-004), then run `( activate_component "$c" && project_setup )` in a subshell (FR-SETUP-002, -003). The subshell keeps one component's settings and functions from leaking into the next, and `activate_component` unsets and redefines them. A component without `project_setup` gets the empty default. The working directory is the repository root, set by `factory` before `load_config` (FR-SETUP-005).
- **Failure** (FR-SETUP-007): the subshell runs in an `||` list, so `set -e` cannot swallow its status. On failure print `ERROR: project_setup of component <name> failed (status N)` to stderr and `return 1` at once, so no later component runs. Success of all returns 0 (FR-SETUP-006).

`core/bin/factory` `setup)` becomes `load_config; setup_project`. The stray indentation of its `source` line is fixed in passing.

Concurrency: none, components are prepared one at a time. Compatibility: flat projects behave as before; projects with components now get their setups run on the runner, and a failing setup now fails the *Prepare* step instead of being silently skipped.

## Refactoring

None beyond the `setup)` branch calling the new function.

## Files to change

- `core/bin/lib.sh`: add `setup_project`.
- `core/bin/factory`: `setup)` calls `setup_project`; header comment says `project_setup of the project (of every component when declared)`.
- `docs/MONOREPOS.md`: state that `factory setup` runs every component's `project_setup` in declaration order.
- `CHANGELOG.md`: fix entry.
- `tests/setup.test.sh` (new): all test cases below.

## Technical IDs

| TS | Implements | Description |
|----|------------|-------------|
| TS-SETUP-001 | FR-SETUP-001 | `setup_project` calls `project_setup` directly when no components are declared. |
| TS-SETUP-002 | FR-SETUP-002, FR-SETUP-006 | Loop over `component_names`, one subshell per component; return 0 when all pass. |
| TS-SETUP-003 | FR-SETUP-003, FR-SETUP-005 | `activate_component` in the subshell; no `cd`, the entry point already sits at the repository root. |
| TS-SETUP-004 | FR-SETUP-004 | `echo "==> setup: $c"` before each component. |
| TS-SETUP-005 | FR-SETUP-007 | `||` handler prints the error naming the component and returns 1. |
| TS-SETUP-006 | FR-SETUP-008 | Reuses `load_config`/`check_components`; `setup_project` is never reached on an invalid declaration. |

## Test files

All in `tests/setup.test.sh`, following the style of `tests/components.test.sh` (temporary git repository, real `core/bin/factory setup`).

| TC | Test file |
|----|-----------|
| TC-001 to TC-019 | `tests/setup.test.sh` |
| TC-020 | `tests/components.test.sh`, `tests/static.test.sh` (existing, run by `tests/run.sh`) |

## Manual follow-up

None. The workflows already call `factory setup`; no change outside the editable paths is needed.
