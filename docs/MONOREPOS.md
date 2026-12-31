# Monorepos: several subprojects in one repository

This guide is for the owner of a repository that holds several independently built parts. For example, a Rust server, a Kotlin Android app and a folder of Bash scripts. It covers declaring each part as a **component**, what a change then does, adding a component later, and the stops you may meet. The reference of every setting is in [CONFIGURATION.md](CONFIGURATION.md#monorepos-components-factory_components). [examples/monorepo/config.sh](../examples/monorepo/config.sh) is a complete configuration for the three parts above.

## Why components

With one flat `config.sh`, every change runs one suite, one set of tools and one live system: those of the whole repository. A change to a script would build the Android app and start the server. With components, a change is bound to the parts it touches:

- **One suite.** Only that component's `project_tests` runs at the gates.
- **Its own permissions.** The agents may edit only that component's paths (`FACTORY_CODE_PATHS`) and run only its commands (`FACTORY_CODE_COMMANDS`).
- **Its own stack.** The agents are told only that component's stack and test command.
- **Its live system, or none.** It is started and driven by the verify stage only if the component defines `project_start`. A component without one (an app, a library, scripts) is verified through its tests.

No label is needed on the issue. The factory finds the components from the technical specification.

## Setting up a new monorepo

1. **Install** as for any project: `install.sh --target <repo> --with-github`, then the secrets of [GITHUB.md](GITHUB.md).
2. **Write the shared part of `.factory/config.sh`**: the base branch, the documentation root, the sensitive paths and one-way doors. These apply to every component.
3. **Declare the components**, one `<name>=<root>` each, with a lower-case name and a relative root:
   ```sh
   FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/" "tools=tools/")
   ```
4. **Write one function per component**, `component_<name>` (`-` in a name becomes `_`). It sets that component's settings and commands:
   ```sh
   component_tools() {
     FACTORY_STACK="Bash scripts in tools/, tests in tools/tests/*.test.sh"
     FACTORY_TEST_HINT="shellcheck tools/*.sh, then bash tools/tests/run.sh"
     FACTORY_REQUIRED_TOOLS=(shellcheck)
     FACTORY_CODE_PATHS=("tools/*.sh" "tools/tests/**")            # default: "tools/**"
     FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/*)")
     FACTORY_TEST_FILE_PATTERN='^tools/tests/.*\.test\.sh$'         # from the repository root
     project_tests() { shellcheck tools/*.sh && bash tools/tests/run.sh; }   # required
   }
   ```
   - **Per component**: `FACTORY_STACK`, `FACTORY_TEST_HINT`, `FACTORY_REQUIRED_TOOLS`, `FACTORY_CODE_PATHS`, `FACTORY_CODE_COMMANDS`, `FACTORY_TEST_FILE_PATTERN`, `FACTORY_LOCKED_EXTRA`, `FACTORY_VERIFY_URL`, `FACTORY_VERIFY_COMMANDS`, and the functions `project_setup`, `project_tests` (required), `project_red_checks`, `project_start`, `project_ready`, `project_stop`. Set outside a component function, these are ignored once components are declared, including a top-level `project_setup`.
   - **`project_setup` runs for every component.** `factory setup`, the workflow's *Prepare* step, runs each component's `project_setup` in the order of `FACTORY_COMPONENTS`, each with its own component's settings, and stops at the first one that fails. Fetch a component's dependencies there. If you added a `project_setup` to `.factory/local/gates.sh` that loops over the components, remove it: it is no longer needed and would run each setup twice.
   - **Paths and patterns start at the repository root** (`^tools/tests/…`, not `^tests/…`). Keep a component's `FACTORY_CODE_PATHS` inside its root: `factory doctor` warns otherwise, since a change bound to one component could then edit another.
   - **Commands run from the repository root.** Change directory in a subshell: `project_tests() { (cd apps/locator && ./gradlew test); }`. An agent's allowed commands are matched as typed: `Bash(./gradlew test:*)` lets the agent run `./gradlew test` only from that directory, so the stack description should say where to run it.
   - **`project_start` only for a part with a live system** the verify stage can drive with its commands, such as an HTTP server and `curl`.
5. **Keep `techspec` out of `FACTORY_SKIP_STAGES`.** With components, the technical specification is what binds a change to its components, and the factory refuses to skip it.
6. **Check the runner has every toolchain.** A component's `FACTORY_REQUIRED_TOOLS` are checked when a change of that component starts. GitHub's `ubuntu-latest` image has many toolchains. Install what it lacks in that component's `project_setup`, which `factory setup` runs for every component before each run, or use a self-hosted runner image with all of them (`FACTORY_RUNNER`, [GITHUB.md](GITHUB.md#runners)).
7. **Run `.factory/core/bin/factory doctor`.** It loads each component on its own and reports:
   - a missing function or `project_tests`;
   - a root that does not exist;
   - a code path outside its root, or one that is a sensitive path;
   - a missing tool;
   - whether the component has a verify stage.
8. **Commit, and give it a first issue** that touches one component (next section).

## What a change does

**One component.** The specification stages (spec, use cases, test cases) see every component's stack, since the request may concern any of them. The technical specification names the files to change. The `techspec` gate binds the change to the components whose roots those paths are under, and records them in `state.json`. From then on, the run is an ordinary run with that component's settings.

**Several components.** The technical specification must also write the **contract** between them, once: `<docs>/specifications/<subject>/contract.md`, or an OpenAPI or JSON Schema `contract.*`. It gives each endpoint or message, its fields and types, status codes and errors, ordering and idempotency rules, and examples. The `techspec` gate refuses a change across components without one, or with open points (`TBD`, `TODO`, "to be decided", a field without a type). A gap only you can settle comes to you as questions. Then the `split` stage:

1. merges the specifications and the contract in a pull request of their own, before any code;
2. opens one sub-issue per component (`type:technical`, labelled for the factory). Each sub-issue is an ordinary one-component run from the test cases, on its own branch. The sub-issues do not wait for each other.
3. Each one's test cases include **contract tests** derived from the contract's examples. Neither side can edit the contract. A side that finds a gap stops (`contract`, below) and reports it on the parent issue, so that every side follows the same fix.
4. The parent issue, the **split issue** (label `factory:split`), closes by itself. The split issue closes once every component sub-issue is finished and at least one is merged, also when you merged the last one by hand (a one-way door or sensitive files): the supervisor's next pass closes it, and a factory run that merges the last component closes it at once. A component closed without a merge (as not planned, or by hand with no merged pull request) counts as finished, and the closing comment lists it as closed without a merge. With no component merged, the split issue stays open with no comment and waits for the owner, and the supervisor's summary says so on every pass. A split issue you reopen after the factory closed it stays open until it has a new sub-issue and all its sub-issues are finished again.

**Small changes.** The label `factory:small` still skips the use cases, but not the technical specification, which binds the change to its component ([COSTS.md](COSTS.md)).

## Adding, renaming or removing a component

- **Adding one:**
  1. Add its `<name>=<root>` to `FACTORY_COMPONENTS` and its `component_<name>` function.
  2. Run `factory doctor`, and commit on the base branch.
  
  Changes in flight are not affected: each one is bound to the components recorded in its `state.json`.
- **Renaming one:** let the changes bound to it finish first. A change whose recorded component no longer exists fails at its next run with `component <name> is not declared`.
- **Removing one:** the same. Its files then belong to no component, and a change to them is refused at `techspec` (below).
- **Turning a flat configuration into components:**
  1. Do it when no change is past `techspec`. A change that passed it before has no components recorded, and would run its remaining stages without any component's settings.
  2. Follow "From 0.5 to 0.6" in [UPDATING.md](../core/docs/UPDATING.md).

## Code outside every component

A file under no component root, such as a root build file, the CI configuration or a shared library folder that is not declared, belongs to no component. A change whose technical specification names only such files is refused at the `techspec` gate: "the technical specification names no path under a component root".

- **Root files a human maintains** (CI, the factory, dependency manifests) are sensitive anyway, and the factory never merges them. Leave them out.
- **A shared library** used by several components can be a component of its own (`"shared=libs/shared/"`), with its own tests. A change to it and to a component that uses it then spans two components: it gets a contract and is split like any other.
- **Documentation** under the documentation root belongs to the specification stages, whatever the components.

## Stops you may meet

| Where | Message or reason | What to do |
|---|---|---|
| `techspec` gate | names no path under a component root | the change touches no component: point the issue at one, or declare the folder as a component |
| `techspec` gate | spans the components … but writes no contract / the contract has open points | usually fixed on the agent's second attempt; otherwise answer the questions on the issue |
| a component's sub-issue | `contract` (`factory:needs-input`) | one side found a gap in the contract: fix the contract on the base branch (the parent issue names it), then answer on the sub-issue; the other sides follow the same contract |
| any run | `component <name> is not declared` / `must define project_tests` | the configuration changed under a change in flight: restore the component, or move the change back as WORKFLOW.md says |
| `factory doctor` | a component error | fix `config.sh` before giving the factory work |
