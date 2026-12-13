# Blocking review findings (round 1)

## R1-04 [spec] `CHANGELOG.md:11`

FR-AIREQ-017 and the project rule that the entry "says what the change does for a project": the bullet "The run summary and the stage durations work as in 0.15.1." describes nothing this change does and has nothing to do with AI requests. Suggested fix: remove the line. The version step (minor, 0.15.1 → 0.16.0) matches docs/RELEASING.md: this is new behaviour, and no project or change in flight has to act, because labels are created automatically and a missing triage `kind` falls back to `could`. No `### Upgrade notes` section is needed.

Triage: Confirmed in `git diff main...HEAD -- CHANGELOG.md`: this pull request adds `- The run summary and the stage durations work as in 0.15.1.` (CHANGELOG.md:11), which describes nothing the change does and suggests to projects that something about those features changed. The release entry is a requirement of the issue (Documentation) and must say what the change does; no test refers to the line, so removing it is safe.

