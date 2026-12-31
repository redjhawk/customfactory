# Running the factory on GitHub

This guide takes a repository with the factory installed (`install.sh --with-github`) to its first issue built by the factory. `factory doctor` checks most of it; run it after each step.

## The two secrets

**`CLAUDE_CODE_OAUTH_TOKEN`**: the Claude account the agents run on. Create a long-lived token on your machine and store it without printing it:

```sh
claude setup-token
gh secret set CLAUDE_CODE_OAUTH_TOKEN -R <owner>/<repo>   # paste the token when asked
```

**`FACTORY_TOKEN`**: a GitHub token of the repository's owner, used only by the factory's scripts (agents never see it). Create a **fine-grained** personal access token (Settings → Developer settings → Fine-grained tokens) with access to **this repository only**, an expiry date, and these repository permissions:

| Permission | Access | What needs it |
|---|---|---|
| Contents | Read and write | pushing the work branches, merging pull requests |
| Pull requests | Read and write | opening the pull request, posting the review, merging |
| Issues | Read and write | comments, stage labels, follow-up and base-bug issues, reading issue dependencies; the use cases of `factory tickets` (factory-tickets.yml), created as the owner so that the factory follows their bodies, and their sub-issue links |
| Actions | Read and write | the supervisor reads the factory's runs, launches an issue by a dispatch of the factory workflow and dispatches its own next run; a repair downloads the agents' logs |
| Commit statuses | Read | waiting for the pull request's CI before merging (check runs are read with Contents and Pull requests; fine-grained tokens have no Checks permission) |
| Workflows | Read and write | only for update pull requests that change `.github/workflows/` (see [UPDATING.md](../core/docs/UPDATING.md)) |
| Metadata | Read | always granted |

```sh
gh secret set FACTORY_TOKEN -R <owner>/<repo>
```

Why not the workflow's own `GITHUB_TOKEN`: issues created with it are authored by `github-actions`, and the factory never takes instructions from them (factory-tickets.yml fails without `FACTORY_TOKEN` rather than create such issues). Also, comments and labels made with it do not start other workflows, and the factory relies on that (the supervisor relaunches a run with a comment). Runs dispatched with it also ended in `startup_failure` in practice.

## Repository variables

All optional (Settings → Secrets and variables → Actions → Variables):

| Variable | Default | Effect |
|---|---|---|
| `FACTORY_BASE_BRANCH` | `main` | the branch the workflows check out and the factory merges into (keep it equal to `.factory/config.sh`) |
| `FACTORY_RUNNER` | `ubuntu-latest` | the runner label of the factory's jobs |
| `FACTORY_MAX_ACTIVE` | `1` | issues in development at a time; issues that wait for another issue do not count; `0` stops new launches, keeps relaunches |
| `FACTORY_SUPERVISOR` | on | `off` stops the supervisor entirely |
| `FACTORY_SUPERVISOR_LOOP` | on | `off` keeps the supervisor on events and on GitHub's schedule, without the job that waits 13 minutes to dispatch the next run (see costs below) |
| `FACTORY_QUEUE_LABEL` | none | a label an issue must carry to be launched, e.g. `ready-for-agent` |
| `FACTORY_QUEUE_SKIP_LABELS` | none | more labels that keep an issue out of the queue (comma-separated) |
| `FACTORY_QUEUE_BY_REQUEST` | on | `off` lets use cases of different requests interleave in the queue |
| `FACTORY_LIMIT_PATTERN` | none | more account-limit messages for the supervisor's probe (extended regex) |
| `FACTORY_MODEL` | each agent's default | one model for every agent, in place of the defaults (Opus for spec, tests, implement, verify, review-spec, triage, repair; Sonnet for the others): `claude-opus-5-5` puts them all on Opus |
| `FACTORY_MODEL_<AGENT>` | the agent's default | one agent's model, winning over `FACTORY_MODEL`; agents named as for the effort below (see [CONFIGURATION.md](CONFIGURATION.md#model-factory_model)) |
| `FACTORY_MAX_BUDGET_USD` | none | the most one agent session may spend; a session that reaches it stops the run for you (`agent-limit`). See [COSTS.md](COSTS.md) |
| `FACTORY_EFFORT` | `medium` | the reasoning effort of every agent: `low`, `medium`, `high`, `xhigh` or `max` |
| `FACTORY_EFFORT_<AGENT>` | `FACTORY_EFFORT` | one agent's effort, overriding the global one: `SPEC`, `USECASES`, `TESTCASES`, `TECHSPEC`, `TESTS`, `IMPLEMENT`, `VERIFY`, `REVIEW_SPEC`, `REVIEW_STANDARDS`, `TRIAGE`, `MERGE`, `REPAIR`, `TICKETS` (see [CONFIGURATION.md](CONFIGURATION.md#reasoning-effort-factory_effort)) |
| `FACTORY_UPDATES` | `pr` | the daily `factory-update` workflow: `pr` opens an update pull request for you, `auto` also merges it once its checks pass (not when something needs a human), `off` stops it ([UPDATING.md](../core/docs/UPDATING.md)) |
| `FACTORY_TICKETS_LABEL` | `factory:tickets` | the label that starts factory-tickets.yml on a request |
| `FACTORY_CLAUDE_VERSION` | `latest` | the Claude Code version the workflows install; pin it so a new release changes your agents only when you decide |
| `FACTORY_GIT_NAME`, `FACTORY_GIT_EMAIL` | `agent-factory` | the author of the factory's commits |

## Labels

The factory creates the labels it sets itself: its stage labels (`factory:<stage>`), `type:request`, `type:use-case`, `type:technical`, `type:ai-request`, `base-bug`. No label starts a run. Two labels are yours to put on issues, and nothing creates them. Create them once:

```sh
gh label create factory:small   --color C2E0C6 --description "Agent factory: no use cases or technical specification"
gh label create factory:tickets --color 5319E7 --description "Agent factory: split this request into use cases"
```

| Label | Put it on | Effect |
|---|---|---|
| `factory:small` (`FACTORY_SMALL_LABEL`) | an issue, before or during its run | the change skips the use cases and the technical specification ([COSTS.md](COSTS.md)) |
| `factory:tickets` (`FACTORY_TICKETS_LABEL`) | a request you opened | factory-tickets.yml splits it into use-case issues, created with `FACTORY_TOKEN` ([OPERATING.md](OPERATING.md#giving-it-work)) |

`factory doctor` warns when one is missing. The stage labels never remove them.

## Runners

**GitHub-hosted** (`ubuntu-latest`, the default) works as is: the workflows install the Claude CLI, `bubblewrap` and `socat` when they are missing, and the image has git, jq, gh, Node and the usual toolchains. Each job starts clean, which is also the safest setup (see [SECURITY.md](SECURITY.md)).

**Self-hosted** (for example Actions Runner Controller on Kubernetes): set `FACTORY_RUNNER` to its label. Its image needs git, jq, gh, Node, the Claude CLI (or npm, to install it), `bubblewrap` and `socat` (the Claude Code sandbox), the project's own toolchain, and `sudo` only if any of these must be installed at run time. Prefer runners that start a fresh pod per job. On a public repository, read the self-hosted section of [SECURITY.md](SECURITY.md) first.

## Costs

- **Claude.** Every stage is an agent; a change through every stage, with one review round, takes roughly a dozen agent sessions. What each one is sent, its model and its effort decide what it spends. [COSTS.md](COSTS.md) says where the tokens go, what the factory does by default to spend less (0.7 cut a whole run by about two thirds on the evaluation fixture), and what to turn on in a new project. The account's usage limits pause the factory (it resumes after the reset): see "Account limits" in `.factory/core/docs/WORKFLOW.md`.
- **Actions minutes.** The factory's jobs run while agents work (minutes to an hour per stage on large changes). The supervisor's loop keeps a GitHub-hosted runner asleep for 13 of every 15 minutes: free on public repositories, about 37,000 minutes a month on a private one, against 2,000 in the free plan. On a private repository set `FACTORY_SUPERVISOR_LOOP=off`; the supervisor then runs whenever a factory or repair run ends, and on GitHub's 15-minute schedule (best effort: it can be late or skipped), so timed retries and usage-limit resumes may wait longer.

## First issue

1. Run `.factory/core/bin/factory doctor` and fix its errors.
2. Write an issue with `/factory-request` (or by hand: intention, behaviour, rules, acceptance criteria, feature path).
3. Launch a use case (`type:use-case`), not the request that groups them: give its request a priority and let the supervisor's queue launch it, or dispatch the factory workflow with its number (`gh workflow run factory.yml -f issue=<n>`, or Actions → factory → Run workflow), or run `.factory/core/bin/factory run <n>` locally. No label starts a run. The issue's `factory:<stage>` label shows where it is, and every stop is a comment that says why and what to do.
4. Answer questions in a comment on the issue: an owner comment on an issue in the factory (a `factory:<stage>` label, no `factory-hold`) resumes the run.
