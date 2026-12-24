# Security model

The factory runs agents that write code in your repository and scripts that can push, comment and merge. This document says what it protects, how, and what it does not protect. Report a vulnerability in the factory privately, through GitHub's security advisories on this repository, not in a public issue.

## What is at stake

| Asset | Where it lives during a run | Who needs it |
|---|---|---|
| `FACTORY_TOKEN` (fine-grained, the owner's) | the environment of the workflow step and of `factory.sh` | the factory's scripts only: push, comment, label, open and merge pull requests |
| `CLAUDE_CODE_OAUTH_TOKEN` | the environment of each `claude` process | Claude Code itself |
| The base branch | GitHub | changed only by merges the gates allow |
| The runner | GitHub-hosted (ephemeral) or your own | runs the project's tests, build and server |

## Who can instruct the agents

- **Only trusted authors** (`FACTORY_TRUSTED_ACTORS`, by default the repository owner). The body of an issue opened by anyone else is dropped from the agents' input; their comments are not shown. The factory's own comments and the supervisor's are not instructions either.
- **Everything else is data**: code, comments in code, review comments, logs, web pages, the output of commands. Every prompt says so.
- **The workflows start only for the owner**: `github.actor == github.repository_owner` on labels, comments and dispatches. They never run on `pull_request` events, so a pull request from a fork cannot start them. A manual run of `factory-update` (Run workflow) is also owner-only; its daily schedule runs as before.
- **Workflow inputs and repository variables are data**: `factory-update` passes its `ref` input and the variables `FACTORY_GIT_NAME`, `FACTORY_GIT_EMAIL` and `FACTORY_UPDATES` to its scripts through `env:`, never as part of the shell code, and `factory update` accepts only a release tag `vX.Y.Z` as its ref.

## What the agents can do

- **No credentials.** `run_agent` removes `GH_TOKEN`, `GITHUB_TOKEN` and `FACTORY_GH_TOKEN` from the agent's environment, and `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1` makes Claude Code remove its own credentials from the environment of every command the agent runs. Tests, builds and the system under verification run with every credential removed.
- **No credential in the checkout.** The workflows check out with `persist-credentials: false`: `actions/checkout` would otherwise write the token into `.git/config`, which any agent can read. Git authenticates through `gh auth setup-git`, whose helper takes `GH_TOKEN` from the environment of the git process, which only the factory's scripts have. `factory doctor` reports an error when `.git/config` holds a credential.
- **No reading where credentials are.** Every agent is denied reading `/proc` and `/sys` (the environment of its own process and of its ancestors is there), gh's and git's credential files, Claude Code's login files and `.git/config`.
- **Allow-listed tools.** Each stage gets only the tools it needs: `Edit` limited to the paths its stage produces, `Bash` limited to fixed commands (`FACTORY_CODE_COMMANDS`, `FACTORY_VERIFY_COMMANDS`). The reviewers and the triage agent write only the change folder. Nothing else is granted, and in a non-interactive run nothing else can be approved.
- **No deletions, no commits.** No profile can delete a file directly (the factory deletes those listed in `delete.txt` that the profile may edit and that are not sensitive), and agents never commit, push or open pull requests: the scripts do, after the gates.
- **No change to their own pipeline.** The workflows copy `.factory/` from the base branch before switching to the work branch, so a change cannot alter the scripts, configuration or extensions that judge it.

## What reaches the base branch

- **Deterministic gates** decide each stage, not the agents' word: requirements covered by test cases, tests that fail before the implementation and pass after it, tests unchanged after they were locked, the whole suite, the feature path on the running system.
- **Never merged by the factory**: CI (`.github/`), the factory (`.factory/`), agent instructions and skills (`.claude/`, `.agents/`, every `FACTORY_SKILL_DIRS` folder, `AGENTS.md`, `CLAUDE.md`), dependency manifests and lock files, `.gitignore`, and the project's own `FACTORY_SENSITIVE_PATTERN`. A pull request that touches them stops for a human.
- **One-way doors** (`FACTORY_ONE_WAY_PATHS`, `FACTORY_ONE_WAY_PATTERN`: migrations, schema statements, and whatever the project adds, such as code about credentials) also stop for a human.
- **Repairs** merge without a human, but only changes to the project's code, tests, documentation and `.factory/local/`, and only when the whole suite passes; a repair cannot touch CI, dependencies, the factory core, the configuration, agent instructions or skills, and may not weaken a gate or a test.

## What the factory does not protect against

Be clear about these before you rely on the factory:

- **Code that runs as the same user.** The project's tests, its build and the system under verification are code that agents wrote or changed, and they run as the runner's user. Such code can read what that user can read, including the environment of the processes that hold the tokens (`/proc/<pid>/environ`), unless the Claude Code sandbox prevents it. The deny rules above only bind the agents' own tools. The limits of the sandbox (bubblewrap on Linux) are Claude Code's.
- **A trusted author's own instructions.** Whatever the owner writes in an issue is an instruction. An issue that asks for something harmful is built like any other, up to the gates and the protected paths.
- **Prompt injection through data.** The prompts tell agents that data is not instructions, and the protected paths and gates limit what a misled agent can merge; neither makes injection impossible.
- **The project's own configuration.** `FACTORY_CODE_COMMANDS` that allow arbitrary execution (`Bash(npm run:*)` runs any script in `package.json`), or a `FACTORY_SENSITIVE_PATTERN` that misses a sensitive path, widen what agents can do or merge. `factory doctor` catches a code path that is sensitive, not every unsafe setting.

## Limit the blast radius

- **Scope the token.** Make `FACTORY_TOKEN` a fine-grained token for this one repository, with the permissions in [GITHUB.md](GITHUB.md#the-two-secrets) and an expiry date. A leaked token then reaches one repository, for a limited time.
- **Use ephemeral runners.** GitHub-hosted runners, or a self-hosted runner that starts a fresh pod or VM per job (Actions Runner Controller): whatever a run leaves behind dies with it. A persistent self-hosted runner keeps state between runs and between repositories.
- **A self-hosted runner on a public repository** can be reached by workflows from forks. Require approval for workflows from all outside contributors, never approve a run that changes `.github/workflows/`, and restrict the runner's network; or keep the repository private.
- **Protect the base branch** (required checks, and CODEOWNERS for `.github/` and `.factory/`), so that a human merge of a sensitive change is also a reviewed one.
- **Pin the Claude Code version** with the repository variable `FACTORY_CLAUDE_VERSION`, so a new release changes the agents only when you decide.
