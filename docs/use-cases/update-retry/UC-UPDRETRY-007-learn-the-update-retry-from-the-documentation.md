# UC-UPDRETRY-007: Learn the update retry from the documentation

**Covers:** FR-UPDRETRY-018, FR-UPDRETRY-019, FR-UPDRETRY-020, FR-UPDRETRY-021

## Actor

Owner.

## Preconditions

- The owner wonders what happens to stopped issues after an update.

## Main flow

1. The owner opens `docs/OPERATING.md` and reads that an issue the factory gave up on, or stopped with a merge conflict, is tried once more after an update to a newer version, and that questions, one-way doors, sensitive files and runs cancelled by hand still need the owner.
2. Before updating, the owner reads `core/docs/UPDATING.md` and learns that the first supervisor passes after an update may resume issues the factory had stopped on.
3. For the rules, the owner opens `core/docs/WORKFLOW.md`, section *Supervisor and repair*: which stops are tried again, once per installed version and only for a newer version, that stops waiting for the owner are not, and that update retries take free places before new issues, by request priority then lowest number.
4. The release notes (the `changelog.d/` fragment) say that after an update the supervisor tries once more the issues it had given up on, or that stopped with a merge conflict, with the new version.

## Alternative and error flows

- None.

## Postconditions

- The owner can predict which stopped issues an update resumes and which still wait for them.

## Documentation changed

- `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `core/docs/UPDATING.md`, a `changelog.d/` fragment.
