# Follow-ups of #140

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** the 'start unknown' state is spelled `-` for `runsum_restart` (core/bin/runsumm

**Problem:** the 'start unknown' state is spelled `-` for `runsum_restart` (core/bin/runsummary.sh:52) and `hold` for `progress_restart` (core/bin/progress.sh:202). The comment on `run_before_hook` (core/bin/factory.sh:1300-1302) is one hard-to-parse sentence.

**Suggested work:** use one spelling for both helpers (for example `unknown`), or add a comment in `run_before_hook` that links the two. Split the comment into two sentences.

## R1-02 Problem:** `progress_restart` (core/bin/progress.sh:202-205) treats any non-empty second a

**Problem:** `progress_restart` (core/bin/progress.sh:202-205) treats any non-empty second argument as `hold`, so a typo would be accepted silently.

**Suggested work:** compare the argument with the literal `hold`, or split the function into `progress_hold` and `progress_restart` with no flag.

## R1-03 Problem:** TC-007 in tests/static.test.sh:338-347 matches the words `hook`, `before` and `

**Problem:** TC-007 in tests/static.test.sh:338-347 matches the words `hook`, `before` and `after` anywhere in WORKFLOW.md's first "A stage's duration is ..." sentence. A sentence that says the hooks are *included* would also pass.

**Suggested work:** match the exclusion wording more tightly (for example `not .*hook` or `excluding .*hook`), or accept this as the project's usual check for documentation wording.
