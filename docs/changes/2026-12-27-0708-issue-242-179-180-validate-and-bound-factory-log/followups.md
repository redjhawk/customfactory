# Follow-ups of #242

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem**: the header comment of `tests/retry-attempts.test.sh:4` is longer than the 120-c

**Problem**: the header comment of `tests/retry-attempts.test.sh:4` is longer than the 120-column wrap the other comments use (the sentence about the `sleep` stub was added to the line instead of wrapped).

**Suggested work**: re-wrap lines 2-4 at 120 columns the next time the test file is edited.

## R1-02 Problem**: TC-128 (`tests/retry-attempts.test.sh:145-149`) and TC-114 (`tests/retry-attemp

**Problem**: TC-128 (`tests/retry-attempts.test.sh:145-149`) and TC-114 (`tests/retry-attempts.test.sh:123-125`) run the same setup (defaults, an always failing command) and both assert the pauses `10 20 40`.

**Suggested work**: you could run the setup once and make both TC-114's and TC-128's assertions on that result, keeping both TC IDs because they trace different requirements in `testcases.md`.

## R1-03 Problem**: the loop variable `case` in `tests/retry-attempts.test.sh:80` and `:106` has th

**Problem**: the loop variable `case` in `tests/retry-attempts.test.sh:80` and `:106` has the same name as a bash keyword, which surprises readers even though it works.

**Suggested work**: rename it to `row`, along with its uses (`${case%%:*}`, `${case#*:}`).
