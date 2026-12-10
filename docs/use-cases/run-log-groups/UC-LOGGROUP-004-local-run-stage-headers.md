# UC-LOGGROUP-004: Read stage headers in a local run

**Covers:** FR-LOGGROUP-012

## Actor

Owner.

## Preconditions

- The owner runs `factory run <issue>` in a terminal, not in GitHub Actions.

## Main flow

1. The factory starts a stage attempt.
2. It prints the plain header line `=== <stage> · attempt <a> · round <r> ===`, for example `=== spec · attempt 1 · round 1 ===`.
3. The stage's output follows the header, until the next header or the end of the run.
4. The owner finds a stage by its header line.

## Alternative and error flows

- **3a. A stage is skipped:** no header line is printed for it.

## Postconditions

- Each stage attempt has one header line, with the same name as its group in Actions.
- The output contains no `::group::` or `::endgroup::` line.
