# Behavioural evaluations

The offline tests (`tests/`) prove the factory's scripts. These evaluations prove its **text**: that each stage prompt and each skill makes a real agent do what it says. They run `claude -p`, so they cost tokens (about 0.25–0.50 $ per scenario run with `claude-opus-5-5`).

```sh
evals/run.sh                                  # every scenario once
evals/run.sh --runs 5 --jobs 8                # five times each: a pass rate, not an anecdote
evals/run.sh tests-red-kill-mutants           # one scenario
evals/run.sh --changed origin/main            # only those covering what changed since main
evals/run.sh --list                           # scenarios and what they cover
evals/run.sh --setup-only                     # build every fixture, run no agent (free; part of tests/run.sh)
```

Options: `--model`, `--effort` (default: the factory's `FACTORY_MODEL`, `FACTORY_EFFORT`). Results, with every agent's log and the repository it left, go to `evals/results/<timestamp>/` (ignored by git); `results.json` holds status, reason, time and cost per run. Exit status: 0 all scenarios at their bar, 1 one below, 2 an agent could not run (usage limit, missing CLI): that is not counted as a failure of the text.

## How a scenario works

`evals/scenarios/<name>/scenario.sh` defines:

- `COVERS="prompt:<name> skill:<name> …"`: what it evaluates. `tests/static.test.sh` fails when a prompt or a skill has no scenario.
- `MIN_PASS=0.8` (optional): the share of runs that must pass.
- `setup`: builds the situation, usually with `fixture_shop` (a small Node shop with its own skill, `.agents/skills/shop-errors`, and the factory installed) and the helpers of [lib.sh](lib.sh), such as `remove_change <stage>`, a reference change prepared up to a stage.
- `act`: runs the agent. Stage prompts go through `agent <prompt> <profile>`, which calls the factory's own `run_agent`: same prompt assembly, run context, tool profile and deny rules as production. Skills go through `skill_agent <tools> "<what a person would type>"`. The repair runs the whole `repair.sh` against a stub `gh`.
- `check`: assertions that print why they fail. Prefer outcomes a script can verify over wording: a gate passing, a file the agent must or must not write, tests that pass with the reference implementation and fail with every **mutant** in `fixture/remove/` (`kills_mutant`), a finding that names the planted bug.

Every scenario has a twin that guards against the opposite failure where one exists: asking when the request is ambiguous and not asking when it is clear; finding the broken flow and passing the working one; a review that finds planted problems and one that stays quiet on a clean diff; a decision recorded and a trivial one declined.

## Multi-turn scenarios

A skill that interviews its user, such as `/factory-request`, is evaluated over a whole session with [interview.sh](interview.sh); `skill-request-interview` is the one scenario that does so.

- `interview_play <workdir> "<first message>"` sends the first message, then answers every turn that holds a ❓ with the scripted owner answer `yes`, in the same session resumed with `--resume`. The session stops at the first turn without ❓, or after 12 answers (the 13th turn is played, not answered).
- It writes `transcript.md` after every turn: one `=== assistant <turn>` section per assistant message and one `=== owner <turn>` section per answer, in order. With the run folder as workdir, the transcript lands in the results, `results/<timestamp>/<scenario>/<run>/transcript.md`, next to each call's output (`session-<turn>.jsonl`). Each call's result line also goes to `logs/session-<turn>.json`, so the run's `cost_usd` counts the whole session. A call that fails is an infrastructure error; the partial transcript stays.
- `interview_check <transcript>` reports every defect with its turn and reason: more than one ❓ or ➡️ in a turn, a ❓ without ➡️, a ➡️ without ❓, fewer than three question turns, no priority question naming `must`, `should`, `could` and `wont`.

The offline tests (`tests/interview.test.sh`) run both without a model: `INTERVIEW_CLAUDE` names a stub that stands in for `claude`.

## Adding one

Copy a scenario close to what you need, run `evals/run.sh --setup-only <name>` until the fixture builds, then `evals/run.sh --runs 3 <name>`. Read the agent's output in `results/` before trusting a pass: a check that passes for the wrong reason is worse than none.
