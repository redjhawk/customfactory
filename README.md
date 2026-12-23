# Agent factory

An autonomous software factory for a GitHub repository: agents take an issue from functional specification to a merged pull request (tests first, verification on the running system, two-axis review, triage), stopping to ask only when a functional decision is missing. The supervisor's queue launches the next issue; you can launch one yourself with a dispatch of the factory workflow or `factory run <n>`. No label starts a run. A supervisor resumes interrupted runs and repairs technical stops; your comment on an issue in the factory (one with a `factory:<stage>` label) resumes it after a question.

It installs into an existing repository **without removing or rewriting anything that is already there**: your skills, `AGENTS.md`, `CLAUDE.md` and rules stay as they are, and every agent reads them.

```
issue ─► spec ─► use cases ─► test cases ─► tech spec ─► tests (red) ─► implement (green) ─► verify ─► PR
                                                                              ▲                        │
                                                                              └── blocking ── triage ◄─ review (spec ‖ standards)
                                                                                                │
                                                                                     merge ◄────┘ nothing blocks
```

The full reference is [core/docs/WORKFLOW.md](core/docs/WORKFLOW.md) (installed as `.factory/core/docs/WORKFLOW.md`).

## Documentation

| For | Read |
|---|---|
| setting it up on GitHub: secrets, token permissions, variables, runners, costs | [docs/GITHUB.md](docs/GITHUB.md) |
| choosing the configuration for a stack | [docs/CONFIGURATION.md](docs/CONFIGURATION.md) |
| what a run costs, what is on by default, what to turn on in a new project | [docs/COSTS.md](docs/COSTS.md) |
| a monorepo: several subprojects (a server, an app, scripts) in one repository | [docs/MONOREPOS.md](docs/MONOREPOS.md) |
| day-to-day use: giving it work, following a change, every stop and what to do | [docs/OPERATING.md](docs/OPERATING.md) |
| project rules, stricter gates, hooks, without forking | [docs/CUSTOMIZING.md](docs/CUSTOMIZING.md) |
| updating a project to a new version | [core/docs/UPDATING.md](core/docs/UPDATING.md) |
| the threat model and its limits | [docs/SECURITY.md](docs/SECURITY.md) |
| the stages, gates, state and supervisor, in detail | [core/docs/WORKFLOW.md](core/docs/WORKFLOW.md) |
| releasing a version (maintainers) | [docs/RELEASING.md](docs/RELEASING.md) |
| the evaluations of the prompts and skills | [evals/README.md](evals/README.md) |
| the decisions behind the design | [docs/adr/](docs/adr/) |

## Install

Requirements: `bash` 4+, `git`, `jq`, `sha256sum` (or `shasum`), `gh` and the `claude` CLI; on Linux `bwrap` and `socat` (the Claude Code sandbox).

```sh
# from a checkout of this repository (offline), in a clean working tree of your project:
/path/to/agent-factory/install.sh --target /path/to/your-project --with-github --dry-run   # see the plan
/path/to/agent-factory/install.sh --target /path/to/your-project --with-github

# or a pinned release, verified:
curl -fsSL https://raw.githubusercontent.com/<owner>/<repo>/v0.1.0/install.sh |
  bash -s -- --ref v0.1.0 --repo https://github.com/<owner>/<repo> --sha256 <sha256 of the archive> --with-github
```

Then:

1. Edit `.factory/config.sh`: the stack, the test command (`project_tests`), the paths and commands the agents may use, and `project_start` if you want the verify stage. [examples/go-react/config.sh](examples/go-react/config.sh) is a complete one. A repository with several independently built parts declares them as components instead: [docs/MONOREPOS.md](docs/MONOREPOS.md), [examples/monorepo/config.sh](examples/monorepo/config.sh).
2. Run `.factory/core/bin/factory doctor`: it checks tools, configuration, workflows, and lists the project skills the agents will read.
3. Commit the result: everything the installer did is one reviewable diff.
4. For GitHub Actions: secrets `FACTORY_TOKEN` (contents, pull requests, issues, and Actions write for the supervisor's dispatches) and `CLAUDE_CODE_OAUTH_TOKEN`; optional variables such as `FACTORY_RUNNER`, `FACTORY_BASE_BRANCH`, `FACTORY_MAX_ACTIVE`, `FACTORY_SUPERVISOR`, and the agents' model and effort (`FACTORY_MODEL_<AGENT>`, `FACTORY_EFFORT_<AGENT>`). All of them: [docs/GITHUB.md](docs/GITHUB.md).
5. Create the optional labels once, `factory:small` (a small change: no use cases or technical specification) and `factory:tickets` (split a request into use cases): [docs/COSTS.md](docs/COSTS.md#what-to-turn-on-in-a-new-project) says what else is worth turning on, and `factory doctor` warns about what is missing.
6. Prepare issues with the owner using `/factory-request`: it asks one question per message, asks the request's priority (`must`, `should`, `could` or `wont`) and labels the request with it (the installer and `factory doctor` create the four `priority:*` labels); it creates a `type:request` issue for the need and its use cases as `type:use-case` sub-issues. The supervisor's queue launches the use cases; to start one by hand, dispatch the factory workflow with its number or run `factory run <n>`. The request itself is never developed, and the technical tasks the factory opens are `type:technical` sub-issues of their use case ([docs/OPERATING.md](docs/OPERATING.md)).

## What the installer writes

| Path | Owner | On update |
|---|---|---|
| `.factory/core/` (scripts, prompts, docs, licenses) | the factory | replaced when you did not edit it; an edited file is kept and the new version written beside it as `*.factory-new` |
| `.factory/config.example.sh` | the factory | same |
| `.factory/config.sh`, `.factory/local/` | **you** | never touched after the first install |
| `.agents/skills/factory-*`, `.claude/skills/factory-*` | the factory | same as the core; your own skills in those folders are never touched |
| `.github/workflows/factory*.yml` (with `--with-github`) | the factory | same as the core; a workflow you deleted stays deleted |
| a marked block in `AGENTS.md`, `CLAUDE.md` (only when it does not import `AGENTS.md` already) and `.gitignore` | the factory | the block only; the rest of each file is yours and never changes |
| `.factory/manifest.tsv` | the factory | the list of the above with the hash of what was installed |

The installer's guarantees, each covered by [tests/install.test.sh](tests/install.test.sh):

- It writes only the files of its manifest and its marked blocks. A file that already existed where it wants to write is kept, and the factory's version goes to `*.factory-new`. A managed file you edited is merged with the new version (three-way); when both changed the same lines, yours stays and the merge goes to `*.factory-new`.
- It removes a file only when it installed it, the new version no longer ships it, and nobody edited it. It never runs `rm -r` in the repository, and never replaces a folder with a link.
- It refuses a dirty working tree (`--allow-dirty` to override), works offline with `--from`, verifies a downloaded release with `--sha256`, and `--dry-run` writes nothing.
- `--uninstall` removes what it installed and nobody edited, takes its blocks out of `AGENTS.md`, `CLAUDE.md` and `.gitignore` (leaving them as they were), and keeps your `config.sh` and `local/`.

## Update

A project updates the factory through a pull request: the `factory-update` workflow checks the latest release every day and opens one (and merges it itself with `FACTORY_UPDATES=auto`), with the upgrade notes and anything left to merge by hand; or run `.factory/core/bin/factory update` yourself. Files you edited are merged (three-way, with the installed version as the base), your `config.sh` and `local/` are never touched, and changes in flight resume with the new version. The full guide is [core/docs/UPDATING.md](core/docs/UPDATING.md); releasing a version is [docs/RELEASING.md](docs/RELEASING.md).

After an update, a version's one-off data migrations run with `.factory/core/bin/factory migrate` (0.4.0: `migrate titles`, which gives existing issues the titles that say where they come from); the upgrade notes say when there is one.

## Extend it without forking

Everything project-specific lives in files the updates never touch:

| To… | Use |
|---|---|
| set commands, paths, stack, protected files, one-way doors | `.factory/config.sh` |
| add a rule to one stage or to all | `.factory/local/prompts/<stage>.md`, `.factory/local/prompts/common.md` (appended to the core prompt) |
| make a gate stricter | a `local_gate_<name>` function in `.factory/local/gates.sh` |
| run something around a stage | `hook_before_<stage>` / `hook_after_<stage>` in `.factory/local/hooks.sh` |
| skip optional stages | `FACTORY_SKIP_STAGES="usecases techspec"` |
| keep kinds of review finding out | `.factory/local/out-of-scope.md` |
| add knowledge the agents use | your own skills, in any folder of `FACTORY_SKILL_DIRS`: they are listed in every prompt |

The repair agent follows the same rule: it fixes recurring agent mistakes in `.factory/local/prompts/`, never in the core or in your skills. A bug in the core is fixed here, once, and every project gets it on its next update.

## Where it comes from

CustomFactory is an independently developed software factory. Its base is [pricetracker](https://github.com/redjhawk/pricetracker), where the author designed and implemented the first factory, built for that project alone. CustomFactory generalizes that factory so it installs into any repository, and improves it with the two sources below. That earlier repository's ownership and rights should be confirmed before commercial distribution.

The improvements combine original engineering work with two documented sources:

- **mattpocock/skills** (MIT, pinned to commit `6f7f783`) supplied selected review, test-writing and agent-process practices. Copied and adapted files are identified in `THIRD_PARTY_NOTICES.md` and copied skill folders retain their license notices.
- **Loulen/prompt-driven-software-factory (PDSF)** (no license identified at audited commit `9c19385`) was consulted for workflow concepts. Its ideas were reimplemented in this project's own architecture and wording; no PDSF text or code is claimed to be MIT-licensed.

The provenance list is factual and non-exclusive: future contributions or third-party dependencies must be checked before being added. See `THIRD_PARTY_NOTICES.md` and `docs/LICENSING_AUDIT.md`.

What was fixed on the way:

| Problem found | Here |
|---|---|
| PDSF has no license | PDSF text and code are not assumed to be reusable; this project records its independent reimplementations and uses licensed third-party text only from sources with notices (`THIRD_PARTY_NOTICES.md`, `LICENSE.md` in copied skill folders) |
| PDSF has no versions or checksum | `VERSION`, tags, `--ref` + `--sha256`, the manifest records the source |
| PDSF's installer deletes the skills in `.agents/skills/` and `rm -rf .claude/skills` | manifest-based installer that never deletes what it did not install, never overwrites edits; tested |
| PDSF overwrites local edits on reinstall | edits kept, new version as `*.factory-new`; `doctor` lists them |
| PDSF imposes a branch model in every session | one configurable base branch and one work branch per issue; no branch model in the prompts |
| PDSF auto-merges on the agent's own word | deterministic gates decide; sensitive files and one-way doors always wait for a human |
| PDSF's skills fire on their own, one deletes docs | factory skills are prefixed `factory-`; the interactive ones are user-invoked only; no agent can delete a file directly |
| PDSF's skills wait for answers in unattended runs | stage prompts are non-interactive; only the spec stage asks, through the issue, and the run stops |
| PDSF's internal contradictions, nobody runs it end to end | an end-to-end test runs the whole factory with stub agents in CI |
| pricetracker's prompt told agents to "ignore" parts of the skills | the factory runs the process parts; the skills' technical rules always apply |
| pricetracker opened an issue for every non-blocking finding | an issue only when triage names the consequence; notes go to the change's `followups.md` |
| pricetracker merged schema changes on its own | one-way doors (`FACTORY_ONE_WAY_*`) wait for a human; the PR states the door and the blast radius |
| pricetracker's frontend and backend never met in a test | the verify stage drives the feature path on the running system |
| mattpocock/skills updates itself as a plugin | copied and pinned (commit `6f7f783`); updates come as reviewable diffs |

## Development

Two layers of tests, because the factory is code and text:

| Layer | What it proves | Run |
|---|---|---|
| `tests/` (offline, free, every push) | the scripts: installer guarantees, gates, a whole run with stub agents, supervisor decisions; and that the text agrees with the code (skill frontmatter, prompt ↔ validator JSON contracts, documented settings, every prompt and skill covered by an evaluation) | `tests/run.sh` |
| `evals/` (real agents, costs tokens, on PRs that touch `core/` or `skills/`) | the text: each stage prompt and skill makes a real agent do what it says, through the factory's own `run_agent`, checked by script (gates, mutation testing, planted bugs, twin scenarios against false alarms) | `evals/run.sh` ([evals/README.md](evals/README.md)) |

A prompt or a skill without an evaluation fails the offline tests ([ADR 0004](docs/adr/0004-every-prompt-and-skill-has-an-evaluation.md)).

A test that runs the factory on a fake issue asks for a fresh one, so no two tests share it: it sources `tests/fresh-issue.sh`, takes `ISSUE=$(fresh_issue)` once per scenario and uses `"$ISSUE"` everywhere. Hand-picked issue numbers fail the offline tests: `tests/hand-picked-issues.sh`, run by `tests/run.sh`, names each file and line that writes a number after `factory run` or after a helper that runs the factory (`run_factory`, `start`, `full_run`, `factory_run`, `run_issue`; a new such helper is added to its list).

Decisions about this project are in [docs/adr/](docs/adr/). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## License

MIT, see [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
