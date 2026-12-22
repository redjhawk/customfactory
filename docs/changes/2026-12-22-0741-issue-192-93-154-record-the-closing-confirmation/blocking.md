# Blocking review findings (round 1)

## R1-01 [spec] `docs/specifications/request-preparation/functional.md:38`

The new Exclusions line says "Issue #192 changes only this specification: no skill text, evaluation or test." That is not true of this pull request. It adds four checks to `tests/static.test.sh` (#192 TC-001 to TC-004), a new use case `UC-REQPREP-014` with its README entry, and a technical-specification section. Issue #192 asks the spec to be accurate so that a later stage does not revert legitimate work as scope creep ("A later stage or reviewer that trusts it may treat ... as scope creep and revert it"). This line repeats the same defect for #192's own tests: a reviewer who trusts it could remove the new static checks. Suggested fix: reword it to say that #192 changes no skill text and no evaluation, and adds only offline text checks in `tests/static.test.sh` (plus UC-REQPREP-014). Or drop the line, because the Scope section and technical.md already describe the change.

Triage: Confirmed: functional.md:38 says #192 changes 'no skill text, evaluation or test', but the PR adds four #192 checks to tests/static.test.sh, UC-REQPREP-014 with its README entry and a technical.md section. Issue #192 exists to make this specification accurate so later stages do not revert legitimate work; the new line repeats that defect for #192's own tests.

