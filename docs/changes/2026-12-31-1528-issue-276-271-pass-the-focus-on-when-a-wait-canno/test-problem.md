# Test problem: the `causes()` helper of `tests/supervisor-owner-waits.test.sh` cannot match a cycle line

File: `tests/supervisor-owner-waits.test.sh`, line 186:

```bash
causes() { grep -E '^#[0-9]+(, #[0-9]+)* waits? for (#[0-9]+|itself)' "$FIX/out" | tr '\n' '|' | sed 's/|$//'; }
```

After `waits? for` the regex accepts only `#<n>` or `itself`. The cycle line that FR-OWNERWAIT-007 and the
technical specification (`ownerWaitLines`, line 2) prescribe is `#12, #15 wait for each other`: after `wait for`
comes `each other`, so the regex never matches it. The helper drops that line, and every case that expects it fails
although the supervisor prints it.

Failing cases (all print the expected line, as the summaries in the test output show):

- TC-012, TC-013, TC-014, TC-017, TC-038: `cause lines '', expected '#12, #15 wait for each other'` (or `#12, #15, #18`), while the summary holds `#12, #15 wait for each other`.
- TC-016: `cause lines '#20 waits for #12, #15, which wait for each other', expected '#12, #15 wait for each other|#20 waits for ...'`: the second line matches (`waits for #12`), the first does not.
- TC-035: its first pass checks `causes_are "$CYCLE"`, same cause.

Every other case of the file passes (TC-001..TC-011, TC-015, TC-018..TC-034, TC-036, TC-037, TC-039..TC-045), and
`tests/supervisor.test.mjs` passes in full, including the unit tests of `ownerWaitLines` that expect
`#12, #15 wait for each other`.

Fix: let the regex accept `each other` too, for example

```bash
causes() { grep -E '^#[0-9]+(, #[0-9]+)* waits? for (#[0-9]+|itself|each other)' "$FIX/out" | tr '\n' '|' | sed 's/|$//'; }
```
