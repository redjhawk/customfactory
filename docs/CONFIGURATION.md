# Configuring the factory for a project

`.factory/config.sh` is the project's: the installer creates it once and never touches it again. Every setting, with an example, is in `.factory/config.example.sh`; `factory doctor` checks the result. This guide is about choosing the values.

## Launching

No setting names a label that starts the factory: no label starts a run (the former label setting is gone; a leftover value is ignored). The supervisor's queue launches issues by a dispatch of the factory workflow, and the owner launches one by hand with the same dispatch or with `factory run <n>` locally. With the supervisor off (`FACTORY_SUPERVISOR=off`), only those two launch.

## The suite: `project_tests`

The one function the factory cannot do without. It is the **whole** suite: what must fail at the TDD red gate (with the new tests and no implementation) and pass at the green gate. Put in it everything that would block a merge by a human: formatting checks, linters, unit and integration tests, the build, end-to-end tests. It runs without any credential. If a check is too slow for every attempt, keep it in CI instead: the factory waits for the pull request's checks before merging.

`project_setup` installs dependencies once per run (and in the worktree that checks a reported base-branch bug); keep it offline-friendly afterwards, so tests can run with `--offline` or equivalent.

## What agents may touch: `FACTORY_CODE_PATHS` and `FACTORY_CODE_COMMANDS`

- **Paths** are Claude Code `Edit` globs. List what the developer and the test author must write: source, tests, migrations if the factory may write them, the README if it documents behaviour. Not CI, dependency manifests or infrastructure: those are sensitive, the factory would never merge them, and `factory doctor` reports an error when a code path is sensitive.
- **Commands** are Claude Code `Bash` rules, and nothing else runs. Grant the exact commands of the suite (`Bash(cargo test:*)`, `Bash(npm test:*)`), not a runner of arbitrary scripts: `Bash(npm run:*)` runs any script in `package.json`.
- **A folder of scripts**: grant `Bash(<prefix>/*)`, for example `Bash(bash tests/*)` for `bash tests/install.test.sh`. A rule `Bash(<prefix>/:*)` matches no command under the folder: Claude Code refuses every script in it. `factory update` rewrites such folder command rules, and `factory doctor` warns about them.
- **`FACTORY_TEST_FILE_PATTERN`** (an extended regex) says which files are tests: they lock after the tests stage, and a test outside the pattern is never locked or checked. Make it match where the project's tests really live; agents are told the pattern.
- **`FACTORY_LOCKED_EXTRA`**: files the gates execute that must not change after the red gate either, such as the test runner's configuration.

## What a human must merge: sensitive paths and one-way doors

The factory always protects CI, itself, agent instructions and skills, and dependency manifests. Add the project's own:

- **`FACTORY_SENSITIVE_PATTERN`**: paths that need a human, for any change (deployment, infrastructure, a privileged component, a document that defines the project's scope). `FACTORY_SENSITIVE_EXCEPT` narrows your own pattern, never the core list.
- **`FACTORY_ONE_WAY_PATHS`** and **`FACTORY_ONE_WAY_PATTERN`**: changes that are hard to undo once merged. By default, migration folders and schema statements. A project can match content too: code that mentions credentials, authentication or certificates.

Everything else merges when every gate passes, the review finds nothing blocking, and the pull request's checks pass.

## The verify stage: `project_start`

Define `project_start` and the factory drives each change's feature path on the running system before the pull request. It runs in the background without credentials, in its own process group.

- Start the system the way a user reaches it: the server with a temporary database, the built frontend served by it or beside it.
- **`project_ready`** returns success once the system serves (a health endpoint); without it, the system counts as up when `project_start` still runs after three seconds.
- **`project_stop`** stops a system that `project_start` started elsewhere and returned (`docker compose up -d`).
- **`FACTORY_VERIFY_URL`** and **`FACTORY_VERIFY_COMMANDS`**: where the verifier finds it and with what (`Bash(curl:*)`, a browser CLI).

Without `project_start` the stage is skipped. `FACTORY_SKIP_STAGES` also skips `usecases` and `techspec`.

### Small changes: `FACTORY_SMALL_LABEL`

`FACTORY_SKIP_STAGES` applies to every change. To skip `usecases` and `techspec` for one change, label its issue `factory:small` (`FACTORY_SMALL_LABEL`) before or during its run: a wording fix, a small rule, a change to one function, whose use cases and technical design add nothing to the issue. The specification, the test cases, the tests, the review and the verify stage still run. With components the technical specification still runs, since it binds the change to its components. On the evaluation fixture a small change costs 16 % less; on a real project, where the technical specification reads more code, more. Create the label once: `gh label create factory:small --color C2E0C6 --description "Agent factory: no use cases or technical specification"`.

## What each agent is sent

Every request an agent makes resends its whole context, and Claude Code caches it. The factory keeps that context small:

- **Tools.** An agent is given only the tools its profile allows (`claude --tools`): a reviewer gets `Read`, `Glob`, `Grep` and `Bash`, never `WebFetch`, `Task` or `NotebookEdit`. The definitions of the tools it may not use would otherwise be sent with every request, and they outweigh the rest of a small change.
- **MCP servers.** None (`--strict-mcp-config`): the agents use none, and a server configured for your own sessions on the same machine is not loaded into theirs.
- **Prompt cache: `FACTORY_PROMPT_CACHE_TTL`.** `5m` by default: an agent's session lasts minutes, and 5-minute cache writes cost less than the 1-hour ones Claude Code uses on a subscription. Set `1h` to go back to them. It applies to the repair agent and the supervisor's probe too.

- **Limits.** An agent session stops at `FACTORY_MAX_TURNS` turns (150), and at `FACTORY_MAX_BUDGET_USD` dollars when set (`claude --max-budget-usd`; unset by default). An agent that reaches either stops the run for the owner (`agent-limit`), who splits the issue or raises the limit: relaunching it would run the same session to the same limit again, three times and then in repairs. A typical agent session uses 5 to 20 turns.

On the evaluation fixture, these three cut the cost of a whole run by more than half, with the same results; the saving is smaller on a runner with no MCP server configured.

## Model: `FACTORY_MODEL`

Each agent runs on a default model chosen by what a mistake of its costs:

| Opus (`claude-opus-5-5`) | Sonnet (`claude-sonnet-5-5`), about half the cost |
|---|---|
| `spec`, `tests`, `implement`, `verify`, `review-spec`, `triage`, `repair`: their mistakes go on unchecked (the specification everything follows, the tests that lock, the code, what blocks a merge) | `usecases`, `testcases`, `techspec`, `review-standards`, `merge`, `tickets`: a gate or a later agent checks their work (the test cases gate, the reviews, triage, the suite after a merge, the owner for tickets) |

On the evaluation scenarios, Sonnet passed every scenario of the agents in the second column 3 times out of 3, at 46–71 % less per scenario; it missed one run in 3 of `implement` asking for a dependency and of `verify` finding a broken flow, which is why those stay on Opus.

- `FACTORY_MODEL` sets one model for every agent, in place of the defaults: `FACTORY_MODEL=claude-opus-5-5` runs everything on Opus, as before 0.7.
- `FACTORY_MODEL_<AGENT>` sets one agent's model, and wins over both; the agents are named as for the effort below (`FACTORY_MODEL_REVIEW_STANDARDS`). A variable that names no agent stops the run before any agent starts.

Set them in `.factory/config.sh` or as repository variables (the workflows pass them on). `factory doctor` prints the model of every agent. The supervisor's probe and ranking have their own (`FACTORY_MODEL`, `FACTORY_RANK_MODEL`).

## Reasoning effort: `FACTORY_EFFORT`

Every agent runs with a reasoning effort (`claude --effort`): `low`, `medium`, `high`, `xhigh` or `max`. More effort thinks longer before acting: it catches more, and costs more tokens, time and account limit.

- `FACTORY_EFFORT` sets it for every agent. Default: `medium`.
- `FACTORY_EFFORT_<AGENT>` overrides it for one agent. The agents and their variables:

  | Agent | Variable | Does |
  |---|---|---|
  | `spec` | `FACTORY_EFFORT_SPEC` | the functional specification, questions, the feature path |
  | `usecases` | `FACTORY_EFFORT_USECASES` | the use cases |
  | `testcases` | `FACTORY_EFFORT_TESTCASES` | the test cases |
  | `techspec` | `FACTORY_EFFORT_TECHSPEC` | the technical specification |
  | `tests` | `FACTORY_EFFORT_TESTS` | the failing tests |
  | `implement` | `FACTORY_EFFORT_IMPLEMENT` | the code that makes them pass |
  | `verify` | `FACTORY_EFFORT_VERIFY` | the feature path on the running system |
  | `review-spec` | `FACTORY_EFFORT_REVIEW_SPEC` | the review against the specification |
  | `review-standards` | `FACTORY_EFFORT_REVIEW_STANDARDS` | the review against the project's standards |
  | `triage` | `FACTORY_EFFORT_TRIAGE` | what blocks, what becomes a follow-up |
  | `merge` | `FACTORY_EFFORT_MERGE` | conflicts with the base branch |
  | `repair` | `FACTORY_EFFORT_REPAIR` | the supervisor's repairs of technical stops |
  | `tickets` | `FACTORY_EFFORT_TICKETS` | splitting a request into use cases (`factory tickets`, factory-tickets.yml) |

Set them in `.factory/config.sh`, for everyone who runs the factory, or as repository variables of the same names (the workflows pass them on); `config.sh` wins when both set one. An empty value counts as unset. An unknown level, or a variable that names no agent (`FACTORY_EFFORT_IMPLEMENTS`), stops the run before any agent starts, and `factory doctor` reports it with the effort each agent gets.

```sh
FACTORY_EFFORT=medium
FACTORY_EFFORT_IMPLEMENT=high       # the code, where a missed case costs a round of review
FACTORY_EFFORT_REVIEW_SPEC=high     # the reviews are what catches it
FACTORY_EFFORT_REVIEW_STANDARDS=high
FACTORY_EFFORT_USECASES=low         # mostly a restatement of the specification
```

Where effort pays: the stages whose mistakes the gates do not catch (`spec`, the reviews, `triage`). Where it rarely does: `usecases`, `testcases` and `merge` on small changes. The run log says the effort of each agent (`agent implement (code, effort high)`).

## What agents read

- **The stack**: `FACTORY_STACK` and `FACTORY_TEST_HINT` describe the project and its commands in words, for every agent.
- **Skills**: every model-invoked skill in `FACTORY_SKILL_DIRS` is listed in every prompt and its rules apply. User-invoked skills are left out; `FACTORY_SKILL_EXCLUDE` leaves out more (a skill for a tool the project does not use). `factory doctor` shows both lists.
- **Documentation**: `FACTORY_DOCS` is where specifications, use cases, changes, the glossary and decisions live; `FACTORY_API_CONTRACT` is a canonical API file the spec stages keep current.

## Examples

| Stack | Configuration |
|---|---|
| Go + SQLite backend, React frontend, Playwright (pricetracker) | [examples/go-react/config.sh](../examples/go-react/config.sh) |
| Rust server, Axum + SQLx, integration tests in `server/tests/` | [examples/rust-server/config.sh](../examples/rust-server/config.sh) |
| Monorepo: Rust server, Kotlin Android app, Bash scripts (components) | [examples/monorepo/config.sh](../examples/monorepo/config.sh) |
| Node, no dependencies, the evaluation fixture | `fixture_shop` in [evals/lib.sh](../evals/lib.sh) |

## Tickets (`factory tickets`)

`factory tickets <request>` (and the workflow factory-tickets.yml, started by the label `FACTORY_TICKETS_LABEL`, `factory:tickets` by default) splits a request into use-case issues published with `FACTORY_TOKEN`. Settings, in `.factory/config.sh` or the environment:

- `FACTORY_TICKETS_MAX`: the most use cases one request is split into. Default: `12`.
- `FACTORY_TICKETS_MAX_TURNS`: the agent's turn limit. Default: `60`.

## Monorepos: components (`FACTORY_COMPONENTS`)

Step by step, with adding a component later and the stops you may meet: [MONOREPOS.md](MONOREPOS.md). A complete example with a Rust server, a Kotlin app and Bash scripts: [examples/monorepo/config.sh](../examples/monorepo/config.sh).

A flat `config.sh` describes one component, and stays the way to configure a project with one. A monorepo with independently built parts (a Rust server, an Android app, scripts) declares them instead, so that a change pays only for the part it touches:

```sh
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")   # <name>=<root>
component_server() {
  FACTORY_STACK="Rust HTTP server"; FACTORY_TEST_HINT="cargo test"; FACTORY_REQUIRED_TOOLS=(cargo)
  FACTORY_CODE_COMMANDS=("Bash(cargo test:*)"); FACTORY_TEST_FILE_PATTERN='^server/tests/.*\.rs$'
  project_tests() { (cd server && cargo test); }
  project_start() { (cd server && cargo run); }
  project_ready() { curl -fs http://localhost:8080/health >/dev/null; }
}
component_locator() {
  FACTORY_STACK="Kotlin Android app"; FACTORY_TEST_HINT="./gradlew test"
  FACTORY_CODE_COMMANDS=("Bash(./gradlew test:*)"); FACTORY_TEST_FILE_PATTERN='^apps/locator/.*Test\.kt$'
  project_tests() { (cd apps/locator && ./gradlew test); }   # no project_start: no verify stage
}
```

- **Per component**, set in its `component_<name>` function (`-` becomes `_`): `FACTORY_STACK`, `FACTORY_TEST_HINT`, `FACTORY_REQUIRED_TOOLS`, `FACTORY_CODE_PATHS` (default `<root>**`), `FACTORY_CODE_COMMANDS`, `FACTORY_TEST_FILE_PATTERN`, `FACTORY_LOCKED_EXTRA`, `FACTORY_VERIFY_URL`, `FACTORY_VERIFY_COMMANDS`, and `project_setup`, `project_tests` (required), `project_red_checks`, `project_start`, `project_ready`, `project_stop`. Values set outside the functions are ignored for these. Everything else is shared: sensitive and one-way patterns, documentation layout, effort, labels, `project_security_scan`.
- **No labels on issues.** The specification stages see every component. The technical specification names the files to change, and the change is bound to the components whose roots contain them (recorded in `state.json`). From then on only that component's settings, permissions, suite, test lock and live system apply. A component without `project_start` has no verify stage. `techspec` cannot be skipped with components.
- **Changes across components.** The technical specification writes the contract between them once, as `<docs>/specifications/<subject>/contract.md` (or an OpenAPI or JSON Schema `contract.*`). The `techspec` gate rejects a change across components without one, or one with open points (`TBD`, `TODO`, "to be decided", a field without a type); a gap only the owner can settle goes to them as questions. The `split` stage then merges the specifications and the contract in a pull request of their own, and opens one sub-issue per component, each an ordinary one-component run with its own branch that starts at the test cases. The sub-issues do not wait for each other. Each one's test cases include contract tests derived from the contract's examples, and it cannot edit the contract: a gap stops it (`Category: contract`), and is reported on the parent issue, so every side sees the same fix. The last component merged closes the parent.
- `factory doctor` checks each component: its function, root, tools, and code paths outside its root.

