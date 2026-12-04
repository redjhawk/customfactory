# Sandbox placeholders never reach the work branch

## Purpose

When the factory runs locally, the stage agents' sandbox (Claude Code with bubblewrap on Linux) creates an empty, read-only file in the worktree for each protected path that does not exist (`.env*`, `package.json`, lockfiles, `.npmrc`, `.gitmodules`, shell profiles, `.vscode`, ...). The factory currently commits them, so the pull request carries fake dependency manifests, the sensitive-file rule blocks the merge, and reviewers see unrelated files. The factory must recognise these sandbox placeholders and keep them out of the change, whatever names a given Claude Code version uses.

## Actors

- **Owner**: runs the factory locally or in GitHub Actions and reviews the pull request.
- **Factory**: runs the stage agents, checks their changes, commits and pushes after each stage.

## Definitions

A **sandbox placeholder** is a path in the worktree that, after a stage agent ends, is all of:

1. a regular file of 0 bytes;
2. without write permission for its owner (for example mode `444`);
3. untracked: absent from the work branch's last commit;
4. not ignored by the project's git ignore rules (an ignored file is never committed anyway).

The definition does not depend on the file's name or location.

## Scope

- Every stage that runs an agent and then checks or commits its changes, in local runs and in GitHub Actions runs.

## Exclusions

- Placeholders already committed on a work branch by an earlier factory version: the owner removes them by hand; the factory does not rewrite or clean existing commits.
- Changing the sandbox's configuration so that it no longer creates the files.
- Empty files that are writable (for example a `.gitkeep` or an empty `__init__.py` an agent writes): they are real changes and are committed as before.
- Directories and non-empty files, whatever their permissions.

## Behaviour

- After each agent run, before the factory checks the stage's changes, it removes every sandbox placeholder from the worktree and logs one line per removed path naming it.
- The stage's commit and the pushed work branch contain no sandbox placeholder.
- The factory's checks of a stage's changes (paths the stage may edit, sensitive and dependency files, locked test files, the files listed as changed) never see a sandbox placeholder.
- A tracked file that the stage left empty and read-only is not a placeholder: the factory handles it as any other change.
- When no sandbox placeholder exists, the run behaves and logs exactly as before.

## Failure flows

- A placeholder that cannot be removed (for example the directory is not writable): the factory still leaves it out of the commit and out of the checks, and logs that it could not remove it. The run continues.

## Requirements

- **FR-PLACEHOLDER-001**: A commit the factory makes after a stage agent contains none of the sandbox placeholders present in the worktree when the agent ended.
- **FR-PLACEHOLDER-002**: After a stage agent ends, the factory removes every sandbox placeholder from the worktree before it checks the stage's changes.
- **FR-PLACEHOLDER-003**: The factory logs one line per sandbox placeholder it removes, naming the path.
- **FR-PLACEHOLDER-004**: The factory's checks of a stage's changes (allowed paths, sensitive and dependency files, locked test files) report no finding caused by a sandbox placeholder, so a sandbox placeholder named like a dependency manifest (`package.json`, `yarn.lock`, `.npmrc`) never marks the change as touching dependencies.
- **FR-PLACEHOLDER-005**: An untracked empty file that its owner can write is committed as before.
- **FR-PLACEHOLDER-006**: An untracked file of one byte or more is committed as before, whatever its permissions.
- **FR-PLACEHOLDER-007**: A tracked file is committed as before (modified, emptied or deleted), whatever its size and permissions.
- **FR-PLACEHOLDER-008**: A sandbox placeholder in a subdirectory of the worktree is handled like one at the root.
- **FR-PLACEHOLDER-009**: A sandbox placeholder that cannot be removed is still left out of the commit and the checks, and the factory logs that it could not remove it; the run continues.
- **FR-PLACEHOLDER-010**: The sandbox placeholders are handled after every stage agent, including one the sandbox recreates after the factory removed it in an earlier stage (for example after the tests stage resets the dependency manifests).

## Acceptance criteria

- A stage run in which the worktree holds, after the agent ends, 0-byte mode-`444` untracked files `package.json`, `.env`, `.npmrc` and `sub/.bashrc`, plus the agent's real changes, produces a commit that contains the real changes and none of those four files, and the four files no longer exist in the worktree.
- In the same run, the factory's sensitive-file and allowed-path checks report nothing about the four files.
- An untracked empty writable file and an untracked non-empty read-only file in the same run are both committed.
- A run with no placeholders commits the same files as before this change.
