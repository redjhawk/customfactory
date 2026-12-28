# Test cases: skip the redundant post-update review round (#225)

Conventions. Same harness as `tests/merge-update.test.sh` (TC-001 to TC-024 of #108): offline, a bare origin and a clone per case, the real `factory run`, stubs for `gh` and `claude`. The new cases continue the numbering (TC-025 onwards) and go into `tests/merge-update.test.sh` (TC-025 to TC-028) and `tests/merge-update-docs.test.sh` (TC-029). FR-NNN stands for FR-MERGEUPDATE-NNN, UC-NNN for UC-MERGEUPDATE-NNN. Review rounds are counted by the `review` stage runs recorded by the stubs and by the `rounds` value in the state; expected values are literals.

| TC | Covers | Level |
|---|---|---|
| TC-025 | FR-019, FR-009, FR-006, UC-004 | integration |
| TC-026 | FR-019, FR-010, UC-004 | integration |
| TC-027 | FR-019, FR-009, UC-002, UC-004 A0 | integration |
| TC-028 | FR-019, FR-009, FR-004, FR-011 | integration |
| TC-029 | FR-019 | unit (docs) |

## Cases

### TC-025 Suite failure after an agent-resolved update gives one review round only
- Covers: FR-MERGEUPDATE-019, -009, -006; UC-MERGEUPDATE-004 (main flow step 4).
- Level: integration.
- Given: a ready pull request; `main` and the branch conflict in a non-locked file (`src/cart.txt`), the merge agent resolves it keeping both sides; the suite fails right after the update, then passes after the `implement` round; review and triage find nothing blocking; checks are green.
- When: `factory run` is repeated until the change ends (merge → implement → review → triage → merge).
- Then: exactly 1 `review` stage ran in the whole run (the one after `implement`); the `rounds` value in the state is 1; the first `implement` received the suite output as blocking findings; after triage the run went straight to the checks and the merge request; the pull request is merged; the state's conflict resolution count is 1.
- Corner cases: the second pass of the merge stage does not run the review (no `review` event between the triage and the merge request); a relaunch of `factory run` between triage and merge gives the same result (the "review already done" fact survives in the state, not in memory).

### TC-026 The redundant round no longer stops the run at the round limit
- Covers: FR-MERGEUPDATE-019, -010; UC-MERGEUPDATE-004.
- Level: integration.
- Given: as TC-025, with `FACTORY_MAX_ROUNDS=1` so that the review after `implement` uses the last round of the series.
- When: the run goes on to its end.
- Then: no stop `factory:needs-input` with reason too many rounds; the pull request is merged; 1 review round counted.

### TC-027 A later update with agent-resolved files requires its own review round
- Covers: FR-MERGEUPDATE-019, -009; UC-MERGEUPDATE-002, UC-MERGEUPDATE-004 A0.
- Level: integration.
- Given: as TC-025 up to the triage that returns the change to the merge stage; then `main` gets a new commit that conflicts again with the branch in `src/cart.txt` (second conflict, count 1 → 2), the merge agent resolves it, and the suite passes.
- When: the merge stage runs again.
- Then: a review round runs on the second update before the merge request (2 `review` stages in the whole run, `rounds` 2); the count is 2; the pull request is merged only after that round.

### TC-028 Suite failure after an update without agent-resolved files still runs no review beyond the implement round's
- Covers: FR-MERGEUPDATE-019, -009; FR-MERGEUPDATE-004, -011.
- Level: integration.
- Given: `main` has a new commit adding `docs/other.txt` (no conflict, no agent file); the suite fails after the update, then passes after `implement`; review and triage find nothing.
- When: the run goes to its end.
- Then: exactly 1 `review` stage ran (the one `implement` always leads to); no review stage at the merge stage; the conflict resolution count is 0; the pull request is merged.

### TC-029 Changelog fragment and technical specification state the rule
- Covers: FR-MERGEUPDATE-019.
- Level: unit (docs).
- Given: the repository files.
- When: the docs test reads `changelog.d/` and `docs/specifications/merge-update/technical.md`.
- Then: a fragment in `changelog.d/*.md` contains exactly the sentence "After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two."; the technical specification's step on the review after the update says that the first review round after the update satisfies the requirement, whatever sent the change to it.
- Corner cases: the fragment is a single sentence in its own file, and a missing fragment fails the test.

## Coverage

FR-MERGEUPDATE-019: TC-025 to TC-029. Its clauses: the first round after the update satisfies the requirement (TC-025, TC-026, TC-028), no further round after triage (TC-025), a later update needs its own (TC-027), the changelog sentence (TC-029).
