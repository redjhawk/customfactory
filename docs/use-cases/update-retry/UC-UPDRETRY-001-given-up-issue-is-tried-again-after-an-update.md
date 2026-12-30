# UC-UPDRETRY-001: An issue the factory gave up on is tried again after an update

**Covers:** FR-UPDRETRY-001, FR-UPDRETRY-002, FR-UPDRETRY-008, FR-UPDRETRY-013

## Actor

Supervisor (Owner installs the update).

## Preconditions

- #213 is open, in the factory, with no `factory-hold` label.
- The supervisor gave up on #213 at the merge stage while 1.4.0 was installed (`give-up` comment, `factory:needs-human`), or its run stopped with `merge-conflict` then. No owner comment came after.
- 3 relaunches and 2 repairs were made at the merge stage before the stop.
- A place of `FACTORY_MAX_ACTIVE` is free.

## Main flow

1. The owner merges the update pull request (or it merges itself): `.factory/core/VERSION` on the base branch is now 1.6.0.
2. On its next pass the supervisor reads the installed version 1.6.0 and the version of the stop of #213, 1.4.0. 1.6.0 is newer.
3. The supervisor posts one comment on #213 that names 1.4.0 and 1.6.0 and says the factory tries once more.
4. The supervisor resumes #213 at the merge stage, where it stopped.
5. The summary lists `#213 tried again after the update from 1.4.0 to 1.6.0`.

## Alternative and error flows

- **5a. The new try crashes:** the earlier relaunches and repairs do not count, so the supervisor relaunches it after 15 minutes, as for a first crash.
- **2a. Versions compare as numbers:** 1.10.0 is newer than 1.9.0.

## Postconditions

- #213 runs again from the stage where it stopped, with a comment on it naming both versions.
- The new try has the full relaunch and repair limits.
