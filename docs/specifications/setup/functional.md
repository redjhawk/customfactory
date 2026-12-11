# Setup: preparing the runner (`factory setup`)

## Purpose

`factory setup` prepares a machine (a GitHub runner or an owner's checkout) so that the project's suites can run there, including offline suites. It runs the project's `project_setup`. Both workflows (`factory.yml` and `factory-repair.yml`) call it in their *Prepare* step, before the run. At that point the change is not bound to a component yet. In a monorepo (`FACTORY_COMPONENTS` declared), `factory setup` currently runs no component's `project_setup`. A component whose suite runs offline then fails its gates on the runner, because its dependencies were never fetched (issue #67).

## Actors

- **Owner**: writes `.factory/config.sh` and may run `factory setup` by hand.
- **Workflow**: runs `factory setup` in its *Prepare* step before `factory run` or `factory repair`.

## Scope

- What `factory setup` runs for a flat configuration and for a configuration that declares components.
- What it prints, and its exit status on success and on failure.

## Exclusions

- The workflow templates do not change: they keep calling `factory setup` without arguments.
- `factory setup` does not read a change's `state.json` and does not prepare only the components a change is bound to.
- `factory run` and `factory repair` do not run `project_setup` themselves. The base-branch suite check keeps its own behaviour.
- `factory doctor` gets no new check.
- When components are declared, a `project_setup` defined outside every component function in `config.sh` stays ignored, as [MONOREPOS.md](../../MONOREPOS.md) already says.

## Behaviour

### Flat configuration (no `FACTORY_COMPONENTS`)

- **FR-SETUP-001**: Without declared components, `factory setup` runs the `project_setup` of `config.sh` once, as before. Its output and exit status are those of `project_setup`. When `config.sh` defines no `project_setup`, nothing runs and the status is 0.

### Configuration with components

- **FR-SETUP-002**: With components declared, `factory setup` runs the `project_setup` of every declared component, one after the other, in the order of `FACTORY_COMPONENTS`.
- **FR-SETUP-003**: Each component's `project_setup` runs with that component's own settings and functions (as defined in its `component_<name>` function), never with another component's settings or functions. A component that defines no `project_setup` is prepared with nothing to do. It succeeds and the next component follows.
- **FR-SETUP-004**: Before a component's `project_setup` runs, `factory setup` prints a line that names the component, so the output of each component's preparation can be told apart in the log.
- **FR-SETUP-005**: Commands of a component's `project_setup` run from the repository root, as they do in every other place a component's functions run.
- **FR-SETUP-006**: When every component's `project_setup` succeeds, `factory setup` exits with status 0.

### Failure flows

- **FR-SETUP-007**: When a component's `project_setup` fails (non-zero status), `factory setup` stops there. It runs no later component, prints an error that names the failed component, and exits with a non-zero status. The workflow's *Prepare* step then fails, and the run does not start.
- **FR-SETUP-008**: When the components declaration is invalid (a malformed entry, or a declared component without its `component_<name>` function), `factory setup` prints the same error message as the other factory commands give for that problem. It runs no component's `project_setup` and exits with a non-zero status.

### Owner documentation

- **FR-SETUP-009**: The monorepo guide `docs/MONOREPOS.md` tells the owner, where it lists a component's functions and where it explains installing missing toolchains in `project_setup` (issue #76):
  - that `factory setup`, the workflow's *Prepare* step, runs every component's `project_setup`;
  - that they run in the order of `FACTORY_COMPONENTS`, each with its own component's settings;
  - that `factory setup` stops at the first `project_setup` that fails;
  - that a `project_setup` defined outside every component function stays ignored once components are declared;
  - that a `project_setup` in `.factory/local/gates.sh` that loops over the components (the workaround of issue #67) is no longer needed and should be removed, since it would run each component's setup twice.

## States

- No components declared: the flat behaviour (FR-SETUP-001).
- Components declared, none with a `project_setup`: one line per component is printed and the status is 0.
- There is no loading or interactive state. `factory setup` asks no questions.

## Acceptance criteria

1. A configuration with `FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")`, where each component's `project_setup` records that it ran: after `factory setup`, both have run, `server` first, and the status is 0 (FR-SETUP-002, FR-SETUP-006).
2. In the same configuration, each component's `project_setup` sees its own `FACTORY_STACK` (or another component setting), not the other component's (FR-SETUP-003).
3. The output of `factory setup` contains a line naming `server` before the output of `server`'s `project_setup`, and a line naming `locator` before the output of `locator`'s (FR-SETUP-004).
4. When `server`'s `project_setup` exits with status 1, `locator`'s does not run, the output names `server`, and `factory setup` exits non-zero (FR-SETUP-007).
5. A component without `project_setup` next to one with it: the one with it runs, and the status is 0 (FR-SETUP-003).
6. A flat `config.sh` whose `project_setup` records that it ran: it runs once and the status is 0 (FR-SETUP-001).
7. With components declared, a `project_setup` defined outside every component function does not run (Exclusions).
8. A `FACTORY_COMPONENTS` entry without its `component_<name>` function: `factory setup` exits non-zero, and no `project_setup` runs (FR-SETUP-008).
9. `docs/MONOREPOS.md` names `factory setup` and the *Prepare* step together with `project_setup`, says the components are prepared in declaration order and that it stops at the first failure, says a top-level `project_setup` is ignored, and says the `.factory/local/gates.sh` workaround is no longer needed (FR-SETUP-009).
