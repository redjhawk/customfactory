# One more try for the issues the factory gave up on, after an update

## Purpose

The supervisor gives up on an issue after its relaunches and repairs (a `give-up` comment and the label `factory:needs-human`), and a `merge-conflict` stop is never relaunched. From then on only an owner comment resumes the issue, even when a factory update brings the fix the issue needed (#213 and #214 stayed stopped after v1.6.0 brought the branch update). After an update to a newer version, each such issue gets one new try with the new version, so the owner no longer has to look for stopped issues. Use case of #250 (issue #251).

## Actors

- **Owner**: installs factory updates (merges the update pull request, or lets it merge itself), reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, decides for every issue in the factory what to do, launches the queue and writes its summary.

## Definitions

- **Installed version**: the factory version recorded in `.factory/core/VERSION` on the base branch, read at the supervisor's pass.
- **Version of a stop**: the installed version at the time the factory stopped on an issue (the time of its give-up comment or of its `merge-conflict` stop).
- **Stop that an update retries**: the last stop of an open issue in the factory that is either a give-up by the supervisor or a run stopped with reason `merge-conflict`, with no owner comment after it.
- **Update retry**: the one new try the supervisor makes on an issue after the installed version became newer than the version of its stop.
- **Newer**: compared as versions `X.Y.Z`, numerically group by group (1.10.0 is newer than 1.9.0).

## Scope

- The supervisor's decision, comment and summary line for an issue whose last stop is a stop that an update retries, including `factory supervise --dry-run`.
- The place update retries take among the free places of `FACTORY_MAX_ACTIVE`.
- The documentation named below and a changelog fragment.

## Exclusions

- Issues that wait for an answer or a decision of the owner (questions, a one-way door, sensitive files, a run cancelled by hand, a one-way repair waiting for its merge, and every stop other than a give-up or `merge-conflict`).
- Judging from the changelog whether the new version cures a given stop: every stop that an update retries gets its try.
- Changing how and when the supervisor gives up, or how an owner comment resumes an issue.

## Behaviour

### Success flows

- An open issue in the factory whose last stop is a stop that an update retries, whose version of the stop is known and older than the installed version, and that has had no update retry with the installed version: the supervisor resumes it once, at the stage (and round) where it stopped. It posts a comment on the issue that names the version of the stop and the installed version and says the factory tries once more, then starts the run.
- The update retry is a fresh start: the relaunches and repairs made before it do not count against the relaunch and repair limits of the new try, exactly as after an owner comment.
- The new try goes on like any run: when it stops for a reason the supervisor handles on its own (an error, a crash, a usage limit...), the supervisor relaunches or repairs it as usual.
- The new try stops again with a give-up or a `merge-conflict` stop: the issue waits for the owner, as today. Later passes with the same installed version do nothing for it; once a version newer than the version of that new stop is installed, it gets one more update retry.
- The summary lists each issue resumed by an update retry, with both versions, for example `#213 tried again after the update from 1.4.0 to 1.6.0`.

### Places and order

- Update retries respect `FACTORY_MAX_ACTIVE`: each takes one free place, and an issue resumed this way counts as busy afterwards like any running issue.
- Update retries take the free places before any new issue is launched in the same pass: no new issue is launched while an issue eligible for an update retry has no place.
- Among the issues eligible for an update retry, the one whose request has the highest priority (must, then should, then could) goes first, then the lowest issue number; an issue whose request has none of these priorities, or that belongs to no request, comes after them, by lowest number.
- The request in focus never holds back an update retry.
- An eligible issue without a free place is not resumed in this pass and keeps its eligibility: it is resumed in a later pass that has a place. The summary lists it as waiting for a place to try again after the update.

### Not tried

- An issue whose last stop is any other stop (questions, a one-way door, sensitive files, a run cancelled by hand, a one-way repair waiting for its merge, `needs the owner` reasons...): an update does not resume it; its summary line stays as today.
- An issue labelled `factory-hold`, or closed: not tried.
- An installed version equal to or older than the version of the stop (for example 1.6.0 replaced by 1.5.0): not tried.
- An issue that already had an update retry with the installed version: not tried again with that version.
- An issue with an owner comment after its stop: handled by the owner comment, as today; no update retry.

## Failure flows

- When the version of the stop cannot be known, the issue is not tried, and its summary line says that the factory version at its stop is unknown and that it waits for the owner.
- When the installed version cannot be read, no issue is tried in that pass, and the summary says that the installed version is unreadable.
- When the start of the update retry fails (the dispatch is refused), the summary reports the failure and the issue stays eligible for the next pass.

## Requirements

- **FR-UPDRETRY-001**: An open issue in the factory whose last stop is a give-up by the supervisor or a run stopped with reason `merge-conflict`, with no owner comment after it, whose version of the stop is known and older than the installed version, is resumed once by the supervisor at the stage and round where it stopped.
- **FR-UPDRETRY-002**: Before resuming it, the supervisor posts one comment on the issue that names the version of the stop and the installed version (for example `1.4.0` and `1.6.0`) and says the factory tries once more.
- **FR-UPDRETRY-003**: An issue is resumed by an update retry at most once per installed version: later passes with the same installed version do not resume it again, whatever its new try's outcome.
- **FR-UPDRETRY-004**: When the new try ends in a give-up or a `merge-conflict` stop, the issue waits for the owner as today, and gets one more update retry only once a version newer than the version of that new stop is installed.
- **FR-UPDRETRY-005**: An installed version equal to or older than the version of the stop never resumes the issue; versions compare numerically group by group (`X.Y.Z`).
- **FR-UPDRETRY-006**: An update never resumes an issue whose last stop is anything other than a give-up or a `merge-conflict` stop, among them questions, a one-way door, sensitive files, a run cancelled by hand and a one-way repair waiting for its merge.
- **FR-UPDRETRY-007**: An issue labelled `factory-hold`, or closed, is never resumed by an update retry.
- **FR-UPDRETRY-008**: The relaunches and repairs made before an update retry do not count against the relaunch and repair limits of the new try.
- **FR-UPDRETRY-009**: Update retries take free places of `FACTORY_MAX_ACTIVE` only; an issue resumed by one counts as busy.
- **FR-UPDRETRY-010**: In a pass, update retries take the free places before any new issue is launched; no new issue is launched while an issue eligible for an update retry is left without a place.
- **FR-UPDRETRY-011**: Eligible issues take the places in this order: the priority of their request (must, then should, then could), then the lowest issue number; issues whose request has none of these priorities, or of no request, come after, by lowest number. The request in focus does not hold back an update retry.
- **FR-UPDRETRY-012**: An eligible issue left without a place stays eligible and is resumed by a later pass with a free place; the summary lists it as waiting for a place to try again after the update.
- **FR-UPDRETRY-013**: The summary has a line for each issue resumed by an update retry that names the issue and both versions, for example `#213 tried again after the update from 1.4.0 to 1.6.0`.
- **FR-UPDRETRY-014**: When the version of the stop cannot be known, the issue is not resumed, and its summary line says that the factory version at its stop is unknown and that it waits for the owner.
- **FR-UPDRETRY-015**: When the installed version cannot be read, no update retry is made in that pass and the summary says the installed version is unreadable.
- **FR-UPDRETRY-016**: A refused start of an update retry is reported in the summary, and the issue stays eligible for the next pass.
- **FR-UPDRETRY-017**: `factory supervise --dry-run` prints the same decisions and summary lines for update retries as a real pass, and launches, labels and comments nothing.
- **FR-UPDRETRY-018**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, says which stops are tried again after an update (a give-up, a `merge-conflict` stop), once per installed version and only for a newer version, that the stops waiting for the owner are not, and that update retries take free places before new issues, by request priority then lowest number.
- **FR-UPDRETRY-019**: `docs/OPERATING.md` says that an issue the factory gave up on, or stopped with a merge conflict, is tried once more after an update to a newer version, and that questions, one-way doors, sensitive files and runs cancelled by hand still need the owner.
- **FR-UPDRETRY-020**: `core/docs/UPDATING.md` says that the first supervisor passes after an update may resume issues the factory had stopped on.
- **FR-UPDRETRY-021**: A `changelog.d/` fragment says: "After an update, the supervisor tries once more the issues it had given up on, or that stopped with a merge conflict, with the new version."

## Acceptance criteria

- The supervisor gave up on #213 at the merge stage with 1.4.0; 1.6.0 is installed; a place is free → the next pass comments on #213 that the factory went from 1.4.0 to 1.6.0 and tries once more, resumes it at the merge stage, and the summary shows `#213 tried again after the update from 1.4.0 to 1.6.0`.
- That try stops with `merge-conflict` → later passes with 1.6.0 do nothing for #213; after 1.7.0 is installed, one more try.
- #213 had 3 relaunches and 2 repairs at the merge stage before the give-up; its update retry crashes → the supervisor relaunches it after 15 minutes, as for a first crash.
- An issue stopped with questions on 1.4.0; 1.6.0 is installed → not resumed.
- An issue given up on with 1.4.0, labelled `factory-hold`; 1.6.0 is installed → not resumed.
- `FACTORY_MAX_ACTIVE=2`, one issue in development and three given up with 1.4.0 under 1.6.0 → one is resumed now (highest request priority, then lowest number), the other two in later passes, each listed as waiting for a place meanwhile, and no new issue is launched before all three are resumed.
- 1.6.0 is replaced by 1.5.0 after a give-up with 1.6.0 → nothing is resumed.
- A give-up whose factory version cannot be known → not resumed; the summary says the version at its stop is unknown and the issue waits for the owner.
- `factory supervise --dry-run` in the #213 situation → prints the update retry line and changes nothing on GitHub.
