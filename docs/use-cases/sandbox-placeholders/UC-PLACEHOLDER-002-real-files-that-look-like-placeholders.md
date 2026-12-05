# UC-PLACEHOLDER-002 Real files the agent leaves are committed as before

**Covers:** FR-PLACEHOLDER-005, FR-PLACEHOLDER-006, FR-PLACEHOLDER-007

## Actor

Owner, running the factory (locally or in GitHub Actions).

## Preconditions

- A stage agent ended, leaving files that resemble placeholders but fail the definition, for example:
  - an untracked 0-byte file the owner can write (`.gitkeep`, an empty `__init__.py`);
  - an untracked read-only file of one byte or more;
  - a tracked file the agent modified, emptied (even read-only) or deleted.

## Main flow

1. The factory removes the sandbox placeholders, if any (see UC-PLACEHOLDER-001). It leaves the files above untouched.
2. The factory checks the stage's changes, with these files counted as real changes.
3. The factory commits and pushes them with the rest of the stage's changes.

## Alternative and error flows

- **A1, a real file is outside the stage's allowed paths or is sensitive:** the checks report it as for any other change.

## Postconditions

- The commit contains every writable empty untracked file, every non-empty untracked file and every tracked-file change, whatever the size and permissions.
- The commit contains no sandbox placeholder.
