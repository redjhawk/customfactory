# Blocking review findings (round 3)

## R3-01 [spec] `CHANGELOG.md:7`

docs/RELEASING.md: "Leave out *Upgrade notes* when there is nothing to do. `factory update` shows every section between the installed and the new version." This change (create the AI request once, no retry without the priority label) asks nothing of a project. The `### Upgrade notes` added to 1.2.6 only repeats the 1.2.5 note, which belongs to #157 (the factory-update workflow cannot run the ranking agent). A project updating from before 1.2.5 therefore sees the same action twice, and the 1.2.6 entry claims an action for a change that needs none. Suggested fix: remove the `### Upgrade notes` section from 1.2.6 and keep only `### Changes`. The version step is correct: 1.2.5 on main to 1.2.6 is a patch for a fix, one step up.

Triage: Confirmed: CHANGELOG.md:5-7 adds an `### Upgrade notes` section to 1.2.6 that only repeats the 1.2.5 note (CHANGELOG.md:15-17, from #157), while this fix asks nothing of a project. docs/RELEASING.md:30 says to leave out Upgrade notes when there is nothing to do, and `factory update` shows every section to installed projects, so they would see a duplicate, misattributed action. Remove the `### Upgrade notes` section from the 1.2.6 entry and keep only `### Changes`; no test references 1.2.6.

