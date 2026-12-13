# UC-SETUP-004: Learn from the monorepo guide when component setup runs

**Covers:** FR-SETUP-009

## Actor

Owner of a monorepo, setting up the factory or upgrading a project that uses the `.factory/local/gates.sh` workaround of issue #67.

## Preconditions

- The owner has `.factory/config.sh` with `FACTORY_COMPONENTS` declared, or is about to declare it.
- The owner opens `docs/MONOREPOS.md`.

## Main flow

1. The owner reads the list of a component's functions in `docs/MONOREPOS.md`.
2. The guide says that `factory setup`, the workflow's *Prepare* step, runs every component's `project_setup`.
3. The guide says they run in the order of `FACTORY_COMPONENTS`, each with its own component's settings, and that `factory setup` stops at the first one that fails.
4. The owner reads the step about installing missing toolchains in `project_setup`.
5. The guide repeats that a component's `project_setup` runs on the runner, so dependency fetching belongs there.
6. The owner puts dependency fetching in each component's `project_setup`.

## Alternative and error flows

- **A top-level `project_setup`:** the guide says that once components are declared, a `project_setup` outside every component function stays ignored. The owner moves it into the components.
- **The owner has the gates.sh workaround:** the guide says a `project_setup` in `.factory/local/gates.sh` that loops over the components is no longer needed and should be removed, since it would run each component's setup twice. The owner removes it.

## Postconditions

- The owner knows when a component's `project_setup` runs, in which order, and that the first failure stops the Prepare step.
- No component's setup runs twice, and no dependency fetching is left out of `project_setup`.
