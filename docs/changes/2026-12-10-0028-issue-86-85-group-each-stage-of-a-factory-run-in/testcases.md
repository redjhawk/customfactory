# Test cases: issue #86, group each stage of a factory run in the Actions log

Conventions: "GHA" means `GITHUB_ACTIONS=true` in the environment of `factory run`; "local" means it is unset. A group is the span between a `::group::<name>` line and the next `::endgroup::` line. All cases run offline with the stub `gh` and `claude` of `tests/e2e.test.sh`, unless the level says unit. Expected values are literals written here, never read back from the code's own tables.

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-LOGGROUP-001, 002, 003; UC-LOGGROUP-001 | e2e |
| TC-002 | FR-LOGGROUP-004, 007, 008; UC-LOGGROUP-002 | e2e |
| TC-003 | FR-LOGGROUP-005; UC-LOGGROUP-002 | e2e |
| TC-004 | FR-LOGGROUP-006, 002; UC-LOGGROUP-002 | e2e |
| TC-005 | FR-LOGGROUP-007; UC-LOGGROUP-001 | integration |
| TC-006 | FR-LOGGROUP-009, 010; UC-LOGGROUP-003 | e2e |
| TC-007 | FR-LOGGROUP-011, 009; UC-LOGGROUP-003 | e2e |
| TC-008 | FR-LOGGROUP-012; UC-LOGGROUP-004 | e2e |
| TC-009 | FR-LOGGROUP-010, 001; UC-LOGGROUP-003 | e2e |
| TC-010 | FR-LOGGROUP-010; UC-LOGGROUP-003 | e2e |
| TC-011 | FR-LOGGROUP-001, 002; UC-LOGGROUP-001 | e2e |
| TC-012 | FR-LOGGROUP-013 | integration |

## TC-001: a run from spec to techspec shows four groups
- Covers: FR-LOGGROUP-001, FR-LOGGROUP-002, FR-LOGGROUP-003; UC-LOGGROUP-001.
- Level: end-to-end (factory run, stub agent, GHA).
- Given: an issue whose state starts at `spec`, a stub agent whose every stage passes its gate on the first attempt, and the run limited to stop after `techspec` (or its output cut there).
- When: `factory run <n>` runs.
- Then: the `::group::` lines, in order, are exactly `spec · attempt 1 · round 1`, `usecases · attempt 1 · round 1`, `testcases · attempt 1 · round 1`, `techspec · attempt 1 · round 1` (4 lines before any `tests` group); every `::group::` has a matching `::endgroup::` and groups never nest (no `::group::` between a `::group::` and its `::endgroup::`).
- Corner cases: the separator is a space, U+00B7, a space (byte check, not an ASCII dot or hyphen); the run exits 0.

## TC-002: a stage that fails its gate once shows two groups
- Covers: FR-LOGGROUP-004, FR-LOGGROUP-007, FR-LOGGROUP-008; UC-LOGGROUP-002.
- Level: end-to-end (GHA).
- Given: a stub agent whose `tests` stage produces a gate-failing result on the first attempt and a passing one on the second.
- When: the run reaches `tests`.
- Then: the log has `::group::tests · attempt 1 · round 1` then `::group::tests · attempt 2 · round 1`, in that order, and no `tests · attempt 3`. The last line before the `::endgroup::` of attempt 1 is the gate failure line (the line the factory printed for the failed gate before this change, e.g. the one containing `gate`/`failed`); attempt 2's group holds the passing gate result and no failure line.
- Corner cases: the gate failure line is not printed after the `::endgroup::`; the same behaviour holds for one of `spec`, `usecases`, `testcases`, `techspec` (attempt counted against the stage's gate).

## TC-003: implement attempts restart at 1 each time the stage runs
- Covers: FR-LOGGROUP-005; UC-LOGGROUP-002.
- Level: end-to-end (GHA).
- Given: a stub `implement` that fails its gate on attempt 1 and passes on attempt 2 in the first round, and the same again after a triage that sends the change back to `implement`.
- When: the run goes through both runs of `implement`.
- Then: the groups of `implement`, in order, are `implement · attempt 1 · round 1`, `implement · attempt 2 · round 1`, `implement · attempt 1 · round 2`, `implement · attempt 2 · round 2`.
- Corner cases: implement running once and passing → a single group `implement · attempt 1 · round 1`; attempts at the limit (`FACTORY_MAX_ATTEMPTS`) → that many groups and no more.

## TC-004: the round increments after a triage
- Covers: FR-LOGGROUP-006, FR-LOGGROUP-002; UC-LOGGROUP-002.
- Level: end-to-end (GHA).
- Given: a full run in which the first `review` yields findings and the first `triage` sends the change back to `implement`, which then passes.
- When: the run goes to the end (merge).
- Then: all groups for `spec` … `verify`, `pr`, and the first `review` and `triage` end with `round 1`; the groups after that triage (`implement`, `verify`, the second `review`, `triage`, `merge`) end with `round 2`. Literal sequence for the tail: `triage · attempt 1 · round 1`, `implement · attempt 1 · round 2`.
- Corner cases: the pull request's checks fail once after the round-1 triage → the stage that runs after is in round 2; a reviewer re-run because it wrote no findings file adds no group (one `review · attempt 1 · round 1` group only); a run resumed in the middle (state at `review` of round 2) starts at `round 2`, not 1.

## TC-005: preparation, hooks, agent output and gate fall inside the group
- Covers: FR-LOGGROUP-007; UC-LOGGROUP-001.
- Level: integration (real factory scripts, real git repository, stub agent, GHA).
- Given: a project hook for the stage that prints `HOOK-MARKER`, a stub agent that prints `AGENT-MARKER`, a base branch that moved so the stage merges it, and a stage with a gate that prints `GATE-MARKER`.
- When: one stage attempt runs.
- Then: the merge output, `HOOK-MARKER`, `AGENT-MARKER` and `GATE-MARKER` all appear after the attempt's `::group::` line and before its `::endgroup::` line, and none appears in another group or outside.
- Corner cases: a stage without a hook; a stage with an empty agent output (group still opened and closed); output written to stderr by the agent lands in the same group.

## TC-006: lines outside a stage attempt are outside any group, none lost
- Covers: FR-LOGGROUP-009, FR-LOGGROUP-010; UC-LOGGROUP-003.
- Level: end-to-end (GHA).
- Given: a run that prints a start line, runs stages, and stops at a gate that fails its last attempt.
- When: the run ends.
- Then: the start-of-run line precedes the first `::group::`; the stop line that says why (the gate failed on its last attempt) comes after the last `::endgroup::`; with the `::group::`/`::endgroup::` lines removed, the log contains every line (same text and order) that the same run prints with grouping off (local run output minus `=== … ===` headers), so nothing is lost.
- Corner cases: the count of `::group::` equals the count of `::endgroup::`; no line is printed between a stage's `::endgroup::` and the next `::group::` except lines the factory prints between stages, and those sit outside.

## TC-007: a skipped stage has no group
- Covers: FR-LOGGROUP-011, FR-LOGGROUP-009; UC-LOGGROUP-003.
- Level: end-to-end (GHA).
- Given: a small change (so `usecases` and `techspec` are skipped), and in other runs `verify` disabled and `split` with one component.
- When: the run goes through them.
- Then: no `::group::` line contains `usecases`, `techspec`, `verify` or `split` respectively; the "skipped" line the factory prints for each is present in the log and sits outside any group (between an `::endgroup::` and the next `::group::`).
- Corner cases: the groups of the neighbouring stages are still there and in order.

## TC-008: a local run prints plain stage headers
- Covers: FR-LOGGROUP-012; UC-LOGGROUP-004.
- Level: end-to-end (local, `GITHUB_ACTIONS` unset).
- Given: the same stages as TC-001.
- When: `factory run <n>` runs locally.
- Then: the output has the lines `=== spec · attempt 1 · round 1 ===`, `=== usecases · attempt 1 · round 1 ===`, `=== testcases · attempt 1 · round 1 ===`, `=== techspec · attempt 1 · round 1 ===` in that order, one per attempt, and no line contains `::group::` or `::endgroup::`.
- Corner cases: a retried stage prints two headers (attempt 1, attempt 2); `GITHUB_ACTIONS` set to a value other than `true` (e.g. empty or `false`) → local format; the header is on its own line, even when the previous output had no trailing newline.

## TC-009: a stop inside a stage closes the group before the stop line
- Covers: FR-LOGGROUP-010, FR-LOGGROUP-001; UC-LOGGROUP-003.
- Level: end-to-end (GHA).
- Given: runs where a stage (a) writes questions, (b) writes a blocked report, (c) the agent crashes (non-zero exit), (d) the gate fails its last attempt.
- When: each run stops.
- Then: for each, the `::endgroup::` of the stage's group comes before the line that says the run stops and why, and that line is outside any group; the run's exit status is what it was before this change.
- Corner cases: the group is closed even when the agent is killed or `set -e` aborts the stage function (the log never ends with an unclosed group).

## TC-010: an unknown stage prints no group
- Covers: FR-LOGGROUP-010; UC-LOGGROUP-003.
- Level: end-to-end (GHA).
- Given: `state.json` whose stage is `nonsense`.
- When: `factory run <n>` runs.
- Then: the log has no `::group::` and no `::endgroup::` line, and the stop line naming the unknown stage is present.
- Corner cases: the same in a local run → no `===` header.

## TC-011: a resumed run starts its groups at the stage it resumes
- Covers: FR-LOGGROUP-001, FR-LOGGROUP-002; UC-LOGGROUP-001.
- Level: end-to-end (GHA).
- Given: `state.json` at `testcases` after an earlier run stopped on questions.
- When: the run resumes and goes to `techspec`.
- Then: the groups are `testcases · attempt 1 · round 1`, `techspec · attempt 1 · round 1` and none for `spec` or `usecases`.
- Corner cases: a stage that runs once without a gate (`merge`, `pr`) is `attempt 1`.

## TC-012: documentation and changelog
- Covers: FR-LOGGROUP-013.
- Level: integration (static check on files, in the style of `tests/static.test.sh`).
- Given: the repository files.
- When: the test searches them.
- Then: `core/docs/WORKFLOW.md` and `docs/OPERATING.md` each contain the literal `attempt` and `round` group-name format (`<stage> · attempt <a> · round <r>`) and the words "group"; `CHANGELOG.md` has an entry under the unreleased/next version that mentions the stage groups in the log.
- Corner cases: the entry is in the top (newest) section, not in an old release.
