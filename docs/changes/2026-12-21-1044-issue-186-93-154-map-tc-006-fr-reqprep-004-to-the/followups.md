# Follow-ups of #186

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem**: TC-004 in `testcases.md` says the Risks line must not contain `skill-request-wr

**Problem**: TC-004 in `testcases.md` says the Risks line must not contain `skill-request-writes-issues`, but `docs/specifications/request-preparation/technical.md:132` mentions it in a negated sentence, and `tests/static.test.sh:632` filters the whole line with `does not guard|not guard|never sees`, so a line that names writes-issues as the guard and also contains 'not guard' elsewhere would pass.

**Suggested work**: either drop the last sentence of the Risks line and make the check a plain 'does not contain', or tie the negation to the same clause (e.g. `skill-request-writes-issues[^.]*(does not|never)`), and align the TC-004 wording with whichever is kept.

## R1-02 Problem**: `tests/static.test.sh:646` (#186 TC-006) scans its own source for model calls,

**Problem**: `tests/static.test.sh:646` (#186 TC-006) scans its own source for model calls, which depends on the marker lines and order of cases and proves little.

**Suggested work**: keep only the `tests/run.sh runs static.test.sh` assertion and drop the self-scan.

## R1-03 Problem**: `tests/static.test.sh:632` matches the exact negation phrases of the Risks line

**Problem**: `tests/static.test.sh:632` matches the exact negation phrases of the Risks line; `does not guard` is redundant with `not guard`, and rewording to 'is not a guard' would fail.

**Suggested work**: fold into the R1-01 note: either drop the writes-issues half of the check (and the sentence in technical.md) or match one stable negation in the same clause.

## R1-04 Problem**: `tests/static.test.sh:590-593` defines two helpers with different input styles

**Problem**: `tests/static.test.sh:590-593` defines two helpers with different input styles (`exact_section <file>` vs `first_cell_has` on stdin) and a heavier ID regex than needed.

**Suggested work**: if other doc checks reuse them, give them one consistent signature, a scope comment, and move them near the other helpers at the top of the file.
