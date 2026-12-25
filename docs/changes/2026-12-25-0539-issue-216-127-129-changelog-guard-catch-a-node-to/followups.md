# Follow-ups of #216

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem.** The TC-031 block in `tests/changelog-checks.test.sh:705-724` matches exact phra

**Problem.** The TC-031 block in `tests/changelog-checks.test.sh:705-724` matches exact phrases ('not seen', 'single statement', 'heading pattern', 'another file'), so rephrasing the guard header or the specs breaks it.

**Suggested work.** Loosen the matching, for example to a single marker per limit item, or rely on the behavioural cases (TC-025) for the limits that can be exercised.

## R1-03 Problem.** `tests/changelog-guard.sh:42-68`: the variable-name extraction (`substr`/`sub`)

**Problem.** `tests/changelog-guard.sh:42-68`: the variable-name extraction (`substr`/`sub`) is duplicated, and the names `tmpseen` and `tname` say little.

**Suggested work.** Extract an awk function (e.g. `varname()`) used by both branches, and rename to `fixture_seen` / `text_vars`.
