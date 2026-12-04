# Issue #71 Tests fail on main (blocks #64)

The whole test suite must pass on `main`, and today it fails. This blocks the agent factory on #64: its developer reported the failures and the factory reproduced them on `main` at b7739e4.

Fix the code or the tests on `main` so that the whole suite passes (tests/run.sh (all offline tests); bash tests/<name>.test.sh for one file; node --test tests/*.test.mjs), keeping the behaviour that the functional specifications define.

## Output on main

~~~
a flat config.sh is unaffected (gates.test.sh and e2e.test.sh cover it); with components:
  FAIL the config loads
  FAIL a component's settings apply once it is active
  FAIL and the other's do not leak
  ok   a component without its function is an error
  ok   skipping techspec is refused
a change confined to one component
  ok   the run ends without error
  FAIL it is bound to server
  ok   no split
  FAIL only the server suite ran
  FAIL the developer may edit server/ only
  FAIL the developer sees the server stack only
  FAIL the spec stage saw every component
  FAIL the server tests were locked
  FAIL no verify stage, with a log line
a change across components without a contract
  FAIL the techspec gate asks for a contract
a contract with open points
  FAIL the techspec gate rejects it
a change across components with a complete contract
  ok   the run ends without error
  FAIL the specification and contract PR is merged
  FAIL one sub-issue per component
  FAIL each one names its component and the contract
  FAIL and starts in the factory, unblocked
  ok   no code was written
  FAIL the parent is left for its components
cp: cannot stat '/tmp/tmp.Z28RQUAkXV/gh.log.body21': No such file or directory
== supervisor
Not Found
✔ markers count only in comments of trusted authors (1.206741ms)
✔ an issue on hold or with a run in progress is left alone (0.373703ms)
✔ a usage limit is relaunched after its reset, without counting as a retry (0.648549ms)
✔ an error is retried with a growing delay, then repaired (0.391811ms)
✔ a failed gate or a blocked environment is repaired at once (0.247062ms)
✔ a running repair is waited for, and taken as failed once it is too old (0.301906ms)
✔ after a repair the issue is relaunched; two repairs at the same stage, then the supervisor gives up (0.203457ms)
✔ a repair failure is a give-up: only the owner brings the supervisor back (0.096255ms)
✔ no repair while the usage limit holds (0.200913ms)
✔ progress to another stage or round, or an owner comment, starts the retry count again (0.248474ms)
✔ after giving up, only an owner comment brings the supervisor back (0.204409ms)
✔ a run that failed without reporting a stop is a crash; a success or a cancellation is not (0.288024ms)
✔ a base-bug stop waits until the blocking issue is closed (0.160392ms)
✔ a waiting-issue stop waits until the issue it needs is closed, then resumes its stage (0.156296ms)
✔ stops that need the owner are not relaunched (0.125269ms)
✔ an owner comment that started no run is relaunched once its grace period is over (0.160422ms)
✔ a relaunch whose run has not started yet is not repeated (0.082625ms)
✔ while one issue waits for the usage limit, no other issue is relaunched (0.082845ms)
✔ the probe passes only when the agent printed the nonce it read with Bash (0.676791ms)
✔ an issue takes a place while the factory goes on with it without the owner (0.283878ms)
✔ free places count only the busy issues (0.066971ms)
✔ a launched or labelled issue whose run never started is started again, then given up (0.25866ms)
✔ only issues of trusted authors that never were in the factory and are not excluded are launched (0.231499ms)
✔ issues triaged for a human or not ready are not launched, and say why (0.144738ms)
✔ the blockers an issue body declares: sections and leading words, not other references (0.509639ms)
✔ an issue with an open blocker waits; closed blockers and self-references do not block (0.169055ms)
✔ the owner's priority labels come before the agent's order, and age breaks what it left out (4.714954ms)
✔ the request's own order of its use cases comes before the agent's ranking, after the priority labels (0.13265ms)
✔ one request at a time: a request with an issue in the factory keeps the queue until it is finished (0.151999ms)
✔ one request at a time: while its issues wait for the owner, another request's use case is not launched (0.060642ms)
✔ one request at a time: with nothing in the factory, the lowest-numbered request goes first (0.0663ms)
✔ one request at a time: a technical task belongs to the request of its use case (0.052279ms)
✔ the ranking is read from the agent's structured output (0.322857ms)
✔ launching on a repository without the ai-dev label creates it first (36.996887ms)
✔ the start of an issue without runs is the last ai-dev label by a trusted actor (12.415251ms)
✔ lib.sh reads the reset time of a usage-limit message (30.475739ms)
✔ lib.sh deletes the files listed in delete.txt that the profile may edit, and only those (56.821317ms)
✔ blockers come from GitHub's dependencies and from the body, with the state of each (18.592741ms)
✔ a declined request, a missing dependency and an agent at its limit wait for the owner: no retry, no repair (0.300413ms)
✔ the probe recognises the account limits seen in practice, and FACTORY_LIMIT_PATTERN extends them (0.732185ms)
✔ every provider of core/limits.tsv is recognised by its own example, and ordinary failures are not (0.847218ms)
ℹ tests 41
ℹ suites 0
ℹ pass 41
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 228.186987
~~~

## Report of the developer of #64

Category: base-branch

## What fails

`tests/run.sh` fails outside this change's tests. `tests/placeholders.test.sh` passes 40/40, shellcheck is clean, the supervisor tests pass 41/41 and `tests/tickets.test.sh` passes 20/20. These fail:

- `tests/static.test.sh`: "every scenario's fixture builds". Error: `setup failed: /home/runner/work/_temp/factory/config.sh: line 70: tests/run.sh: No such file or directory`.
- `tests/gates.test.sh` (9 failures): "FACTORY_SKILL_EXCLUDE leaves a skill out", "a local addition extends the stage prompt", "code agents edit only the configured paths" (got this repository's own paths: `Edit(core/**) Edit(skills/**) …`), "code agents run only the configured commands" (got `Bash(tests/run.sh) Bash(bash tests/:*) …`, this repository's own commands), "gate_red locks the tests when the suite fails", "tests.lock lists the new test", "gate_red refuses tests that already pass", "test files are not one-way doors", and one more.
- `tests/components.test.sh`: "the config loads" and almost every case after it.
- `tests/e2e.test.sh` (locked by this change, but it fails on cases this change does not touch): 48 failures from the first scenario on ("the state reaches done", "every stage left a commit", …, "fatal: Not a valid object name"). TC-016's own placeholder checks pass ("no commit of any stage holds a placeholder", "the log names each removed placeholder"). Its "every stage committed" and "the change is merged" fail like every other scenario of the file.

## Why this change does not cause it

The runner exports `FACTORY_HOME=$RUNNER_TEMP/factory` (`.github/workflows/factory.yml:91`, the factory installed into its own repository in fad75a8). `load_config` in `core/bin/lib.sh:31` keeps an existing `FACTORY_HOME`. As a result, the throw-away repositories of `gates`, `e2e`, `components` and the eval fixtures load `/home/runner/work/_temp/factory/config.sh`, which is this repository's own configuration, instead of their own `.factory/config.sh`. The failure messages show it: this repository's edit paths and commands, and its `config.sh` line 70. Only `tests/placeholders.test.sh` runs `unset -v FACTORY_HOME`, and it passes completely.

This change only adds `drop_placeholders`. It runs after each `claude -p` call, and it touches only untracked, empty, read-only files. It changes no configuration loading.

## Fix on the base branch

Each test file that builds a throw-away repository (`tests/gates.test.sh`, `tests/e2e.test.sh`, `tests/components.test.sh`, `tests/static.test.sh` and the eval fixture setup in `evals/`) should start with `unset -v FACTORY_HOME`, as `tests/placeholders.test.sh` does. Another option is for `tests/run.sh` to unset it once for all of them.

## State of this change

The implementation is complete: `core/bin/lib.sh` (`drop_placeholders`, called in `run_agent`), `core/bin/repair.sh` (called in `run_repair_agent`), `core/VERSION` 0.8.1 and the `CHANGELOG.md` entry. `run.out` in this folder is the full suite output and is listed in `delete.txt`.

_Opened by the agent factory. When this issue is closed, the supervisor resumes #64._

## Comments by trusted authors

