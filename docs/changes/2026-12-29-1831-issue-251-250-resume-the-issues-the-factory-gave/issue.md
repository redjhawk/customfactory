# Issue #251 [#250] Resume the issues the factory gave up on once after an update

Part of #250

**Outcome**
The owner no longer has to look for stopped issues after a factory update: each issue the factory had given up on gets one new try with the new version, and continues by itself when that version cures its stop.

**Situation**
The supervisor gives up on an issue after its relaunches and repairs (`give-up` comment, label `factory:needs-human`), and a `merge-conflict` stop is never relaunched. From then on only a comment by the owner resumes the issue. The installed version is `.factory/core/VERSION` on the base branch. An update changes it, but nothing looks at the stopped issues again. #213 and #214 stayed stopped this way after v1.6.0 brought the branch update they needed.

**Visible behavior**
- The factory gave up on an open issue with version A, and version B, newer, is now installed → the supervisor resumes the issue once, at the stage where it stopped, with a comment that names both versions.
- The new try stops again → the issue waits for the owner as today; it is not tried again until another newer version is installed.
- The issue waits for a decision of the owner → an update does not resume it.

**Decision rules**
1. Two kinds of stop are tried again: the supervisor gave up, or the run stopped with `merge-conflict`.
2. Stops that ask the owner something or protect a decision are never tried again by an update: questions, a one-way door, sensitive files, a run cancelled by hand, and every other stop outside rule 1.
3. Only a newer version than the one installed when the issue stopped counts; a return to an older version does not.
4. Each issue is tried at most once per installed version.
5. The new try counts as a fresh start for the relaunch and repair limits.
6. The new tries respect `FACTORY_MAX_ACTIVE`: they take free places before new issues are launched, the highest priority request first, then the lowest number. Those without a place wait for a later pass.
7. An issue labelled `factory-hold`, or closed, is not tried.
8. When the version at the time of the stop cannot be known, the issue is not tried, and the supervisor's summary says so.

**Acceptance examples**
- The supervisor gave up on #213 at the merge stage with 1.4.0; 1.6.0 is installed → the next pass resumes #213 at the merge stage and comments that the factory went from 1.4.0 to 1.6.0 and tries once more.
- That try stops with a merge conflict → later passes with 1.6.0 do nothing; after 1.7.0 is installed, one more try.
- An issue stopped with questions on 1.4.0; 1.6.0 is installed → not resumed.
- `FACTORY_MAX_ACTIVE=2`, one issue in development and three given up → one is resumed now, the other two in later passes, and no new issue is launched before them.
- 1.6.0 is replaced by 1.5.0 → nothing is resumed.

**Feature path**
1. The factory gives up on an issue.
2. The owner merges the update to a newer version, or it merges itself.
3. The next supervisor pass comments on the issue and resumes it; its summary lists the issue as tried again because of the update.

**Out of scope**
- Resuming issues that wait for an answer of the owner.
- Deciding from the changelog whether the new version cures a given stop: every stop of rule 1 gets its try.

**Documentation**
- `core/docs/WORKFLOW.md`, section *Supervisor and repair*: which stops are tried again after an update, once per version, and the place they take in the queue.
- `docs/OPERATING.md`: that an issue the factory gave up on is tried again after an update, and which stops still need the owner.
- `core/docs/UPDATING.md`: that the first passes after an update may resume stopped issues.
- A `changelog.d/` fragment saying that after an update the supervisor tries once more the issues it had given up on.

**Depends on**
- nothing


## Comments by trusted authors

