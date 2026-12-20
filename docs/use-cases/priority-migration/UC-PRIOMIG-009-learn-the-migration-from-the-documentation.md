# UC-PRIOMIG-009: learn the migration from the documentation

**Covers:** FR-PRIOMIG-018, FR-PRIOMIG-023

## Actor

Owner (or a maintainer of a project that uses the factory).

## Preconditions

- The owner is about to update, or has updated, a project to the migration release.

## Main flow

1. The owner opens `core/docs/UPDATING.md`.
2. It says what the update changes on GitHub: priorities given, `priority:high`/`priority:low` replaced, `ai-dev` removed from issues and pull requests, AI requests opened, loose issues listed.
3. It says what to review afterwards: the priorities proposed by the ranking agent, the AI requests opened and the loose issues.
4. It says how to do the migration by hand when it did not run; the steps remove `ai-dev` from open and closed issues and from open, closed and merged pull requests.
5. The owner opens `CHANGELOG.md` and finds the entry with upgrade notes saying the same in short.

## Alternative and error flows

- **4a. The migration ran partly:** the owner finishes the listed items by hand with the same steps.

## Postconditions

- The owner knows what changed, what to review and how to migrate by hand.
