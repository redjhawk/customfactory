# UC-PLACEHOLDER-001 Stage ends with sandbox placeholders in the worktree

**Covers:** FR-PLACEHOLDER-001, FR-PLACEHOLDER-002, FR-PLACEHOLDER-003, FR-PLACEHOLDER-004, FR-PLACEHOLDER-008, FR-PLACEHOLDER-010

## Actor

Owner, running the factory locally (the factory is the system acting).

## Preconditions

- A stage agent ran in a worktree of the work branch with the sandbox active.
- When the agent ended, the worktree held sandbox placeholders (0-byte, read-only, untracked, not ignored), for example `package.json`, `.env`, `.npmrc`, `sub/.bashrc`, next to the agent's real changes.

## Main flow

1. The agent ends.
2. The factory finds every sandbox placeholder in the worktree, at the root and in subdirectories, whatever its name.
3. The factory removes each one and logs one line naming its path.
4. The factory checks the stage's changes (allowed paths, sensitive and dependency files, locked test files). The removed placeholders cause no finding; none marks the change as touching dependencies.
5. The factory commits the stage's real changes and pushes the work branch. The commit contains no placeholder.
6. The next stage's agent starts. If its sandbox recreates placeholders, steps 1–5 repeat after it.

## Alternative and error flows

- **A1, no placeholders:** step 3 does nothing and logs nothing; the run behaves and logs as before.
- **E1, a placeholder cannot be removed** (for example its directory is not writable): the factory logs that it could not remove the path, leaves it out of the checks and the commit, and continues the run.

## Postconditions

- No sandbox placeholder exists in the commit or the pushed work branch.
- The checks reported nothing about placeholders.
- Removed placeholders are gone from the worktree, and each removal is in the log.
