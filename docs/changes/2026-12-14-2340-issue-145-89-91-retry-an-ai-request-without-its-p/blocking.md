# Blocking review findings (round 4)

## R4-02 [standards] `CHANGELOG.md:7`

R3-01 is not fixed. docs/RELEASING.md:30 says to leave out `### Upgrade notes` when there is nothing to do, and triage-r3 asked to remove the section from 1.2.6. The change only rewords the bullet, which now starts with 'Nothing to do for this release' and still sits in an Upgrade notes section that `factory update` shows to installed projects. It still repeats the 1.2.5 note. Delete the whole `### Upgrade notes` section (heading and bullet) from the 1.2.6 entry and keep `### Changes`.

Triage: Same defect as R4-01, raised on the standards axis. CHANGELOG.md:5-7 keeps an Upgrade notes section in 1.2.6 that starts 'Nothing to do' and then repeats the 1.2.5 note, against docs/RELEASING.md:30. The CHANGELOG edit is a developer change, made once the test from R4-01 no longer requires the newest entry to hold the 1.2.5 notes.

