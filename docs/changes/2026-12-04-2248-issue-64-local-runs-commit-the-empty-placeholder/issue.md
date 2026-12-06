# Issue #64 Local runs commit the empty placeholder files that the Claude Code sandbox leaves in the worktree

## What happens

When the factory runs **locally** (`.factory/core/bin/factory run <issue>`, factory 0.5.2, Claude Code 2.1.288 on Linux with its bubblewrap sandbox), the stage agents' sandbox leaves **empty, read-only placeholder files** in the worktree root. It creates one for each protected path that does not exist. `checkpoint()` in `bin/lib.sh` runs `git add -A`, so the stage's commit picks them up and pushes them to `ai-dev/issue-<n>`.

Seen in a project (Rust server + Kotlin app, no Node tooling), on the first commit of a run (`docs(spec): functional specification for #<n>`):

```
.env  .env.development  .env.development.local  .env.local  .env.production
.env.production.local  .env.test  .env.test.local  .gitmodules  .npmrc  .yarnrc
.yarnrc.yml  bunfig.toml  package.json  package-lock.json  pnpm-lock.yaml  yarn.lock
```

All are 0 bytes and mode `444`, created when an agent starts. During the implement stage the worktree also got `.bashrc`, `.bash_profile`, `.profile`, `.zshrc`, `.zprofile`, `.gitconfig`, `.ripgreprc`, `.mcp.json`, `.idea`, `.vscode` and `scripts`, all as empty files. They would have been committed at the end of that stage too.

The tests stage's `prepare_tests` removes the manifests (`tests stage: yarn.lock reset to main`), but the next agent's sandbox creates them again and the next `checkpoint` commits them again.

Runs in GitHub Actions did not show this: earlier merged changes of the same project contain none of these files.

## Why it matters

- **The PR carries fake dependency manifests** (`package.json`, lockfiles, `.npmrc`). `is_sensitive` treats them as dependency changes, so the factory will not merge a change that is otherwise safe.
- **Reviewers see unrelated files in the diff**, which can produce `refactor-pr`-style findings and extra rounds. No agent profile can delete them: sensitive files listed in `delete.txt` are kept.
- **Noise and risk:** empty `.env*` files in a branch invite confusion about secrets, and `.gitmodules` or `.npmrc` in the tree could change the behaviour of other tooling.

## Workaround used

On the clone, list the placeholders in `.git/info/exclude`, which is shared by all worktrees. Then delete the ones already committed with a cleanup commit on the work branch, between stages, and resume the run.

```
/.env  /.env.*  /.gitmodules  /.npmrc  /.yarnrc  /.yarnrc.yml  /bunfig.toml
/package.json  /package-lock.json  /pnpm-lock.yaml  /yarn.lock
/.bashrc  /.bash_profile  /.profile  /.zshrc  /.zprofile  /.gitconfig
/.ripgreprc  /.mcp.json  /.idea  /.vscode  /scripts
```

The list is what one run produced. It depends on the sandbox's deny list and may change with Claude Code versions.

## Possible fixes

1. **Commit only real changes.** In `checkpoint()`, before `git add -A`, skip untracked files that are empty, read-only and absent from the base branch.
   - Or remove them after each agent, as `prepare_tests` already does for manifests, but for every agent stage.
   - Or run `git rm --cached` on any added 0-byte file that is not in `origin/$FACTORY_BASE_BRANCH`.
2. **Keep them out of git.** At run start, the factory writes the sandbox's placeholder names to `.git/info/exclude`, so they are never staged.
3. **Stop the sandbox from writing to the worktree.** Configure the stage agents' sandbox so its protected-path mounts do not create files in the working directory, if Claude Code allows it.
4. **Detect it.** Make `doctor` or the PR stage fail on 0-byte files added by the branch outside the documentation and code paths, and name them.

Option 1 or 2, plus a test that runs a stage with such placeholders present and checks the commit contains none of them, would cover it whatever the sandbox does.


## Comments by trusted authors

### redjhawk at 2026-12-06T11:33:03Z

No dependency is missing. The evals check of #74 did not fail: it was cancelled, both by newer pushes and by a manual stop of every run. I re-ran it and it passes (run 47494613477), and both ci checks pass too. Continue with the same tests.

### redjhawk at 2026-12-06T15:11:57Z

No dependency is missing. The evals failures of #74 were not caused by this change: the first run hit the Claude 5-hour usage limit (exit code 2, every agent INFRA), and the second had one known flaky scenario (skill-writing-for-agents-rewrites). The evals were re-run and pass now (run 47645584120), with both ci checks. Continue with the same tests. The misclassification is tracked in #79.

