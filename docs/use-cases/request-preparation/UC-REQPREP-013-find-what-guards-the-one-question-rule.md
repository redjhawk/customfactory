# UC-REQPREP-013: Find what guards the one-question rule from the test-case table

**Covers:** FR-REQPREP-018

## Actor

Maintainer of the factory, changing or trimming an evaluation, or auditing coverage.

## Preconditions

- `docs/specifications/request-preparation/technical.md` has a test-case table and a Risks section.

## Main flow

1. The maintainer looks for what guards FR-REQPREP-004 (one question per message) and opens the test-case table of `docs/specifications/request-preparation/technical.md`.
2. They find TC-006 in a row naming `evals/scenarios/skill-request-interview/`, `tests/interview.test.sh` (the turn checks) and `tests/static.test.sh` (the offline text check).
3. They read the Risks line on two questions in one message: it names the interview scenario as the guard.
4. They change or trim the right scenario, or conclude from the table that the rule is guarded by the interview evaluation and the offline checks.

## Alternative and error flows

- **2a. The maintainer looks at `skill-request-writes-issues`:** the table does not map TC-006 to it, so they see it does not guard the rule (it is a single call that never sees an interview message).
- **2b. They check the rows of TC-004, TC-009 and TC-019:** these rows are unchanged by this change.

## Postconditions

- The maintainer knows where the one-question rule is guarded, and does not think it is guarded twice or not at all.
