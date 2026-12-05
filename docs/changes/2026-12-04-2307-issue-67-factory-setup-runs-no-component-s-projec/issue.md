# Issue #67 factory setup runs no component's project_setup when FACTORY_COMPONENTS is declared

## Summary

With `FACTORY_COMPONENTS` declared (0.6.0+, seen on 0.7.0), `factory setup` runs **no component's `project_setup`**. The workflow's *Prepare* step (`factory.yml`) calls `factory setup` before the change is bound to a component, so a component whose suite runs offline never gets its dependencies, and its gates fail on the runner.

## Steps to reproduce

1. `config.sh` with two components, each with its own `project_setup`, for example:
   ```sh
   FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
   component_server()  { …; project_setup() { cargo fetch --locked --manifest-path server/Cargo.toml; }; project_tests() { … --offline; }; }
   component_locator() { …; project_setup() { apps/locator/gradlew -p apps/locator --no-daemon -q assembleDebug testDebugUnitTest; }
                             project_tests() { apps/locator/gradlew -p apps/locator --offline -q assembleDebug testDebugUnitTest; }; }
   ```
2. Label an issue whose technical specification binds it to `locator`, on a GitHub-hosted runner (empty Gradle cache).

## Expected

The runner is prepared for the component the change is bound to (or for every component while it is not bound yet), so `project_tests` can run offline.

## Actual

The run stops at `implement` with a `dependency` stop: the offline Gradle build cannot resolve the Android Gradle plugin (`Plugin [id: 'com.android.application', version: '8.7.3'] was not found`). Nothing was fetched.

## Cause

- `bin/factory`, `setup)`: `load_config; project_setup`.
- `load_config` (`lib.sh`), when components are declared: `unset -f "${COMPONENT_FUNCTIONS[@]}"`, then `component_defaults` defines `project_setup() { :; }`.
- No component is active at that point (`COMPONENT=""`), so `factory setup` runs the empty default. A top-level `project_setup` in `config.sh` is discarded too.
- Later, `activate_component` binds the change, but nothing calls the component's `project_setup` on the runner afterwards (only `base_suite` does, in its own worktree).

## Suggested fix

Either:
- `factory setup` runs every component's `project_setup` when no component is active (each in a subshell after `activate_component`), or
- `factory setup [<issue>]` reads the change's recorded components from `state.json` and prepares those (all of them before `techspec`), or
- the run calls the bound component's `project_setup` right after `activate_component`, before any gate.

`factory doctor` could also warn when components are declared and a component's `project_setup` would never run on the runner.

## Workaround in a project

`.factory/local/gates.sh` (sourced after the unset) can define a `project_setup` that loops over `component_names` with `activate_component` while `COMPONENT` is empty.


## Comments by trusted authors

