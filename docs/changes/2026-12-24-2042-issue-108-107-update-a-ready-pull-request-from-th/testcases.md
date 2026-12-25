# Test cases: update a ready pull request from the base branch (#108)

Conventions. Every case runs offline, like `tests/base-merge.test.sh`: a bare origin and a clone per case, the real `.factory/core/bin/factory run`, stubs for `gh` (it keeps each issue's and pull request's comments, answers the merge request and the checks) and `claude` (the merge agent records the files it was given and writes a fixed text; the developer, reviewers and triage write fixed output). The change is at the merge stage with the pull request ready; "behind" means `main` has commits the branch lacks. Integration = real git repositories and the real factory scripts. Expected values are literals (file contents, state values, comment text, exit status).

Files: `tests/merge-update.test.sh` (cases TC-001 to TC-021), `tests/merge-update-docs.test.sh` (TC-022 to TC-024), `tests/supervisor.test.mjs` or the existing supervisor test file (TC-020).

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-001, FR-003, FR-006, FR-007, FR-008, UC-001 | integration |
| TC-002 | FR-003, UC-001 A1 | integration |
| TC-003 | FR-001, FR-004, FR-005, FR-011, FR-012, FR-015, UC-002 | integration |
| TC-004 | FR-009, FR-010, UC-002, UC-007 | integration |
| TC-005 | FR-002, FR-001, FR-004, UC-003 | integration |
| TC-006 | FR-016, UC-003, UC-008 | integration |
| TC-007 | FR-016, FR-003, UC-008 | integration |
| TC-008 | FR-006, UC-004 | integration |
| TC-009 | FR-007, FR-008, UC-004 | integration |
| TC-010 | FR-007, FR-008, UC-001, UC-004 | integration |
| TC-011 | FR-013, FR-011, FR-012, UC-005 | integration |
| TC-012 | FR-011, FR-012, UC-005 | integration |
| TC-013 | FR-014, FR-011, UC-006 | integration |
| TC-014 | FR-014, UC-006 | integration |
| TC-015 | FR-014, UC-006 | integration |
| TC-016 | FR-014, FR-004, UC-006 | integration |
| TC-017 | FR-005, FR-015, UC-009 | integration |
| TC-018 | FR-010, UC-007 | integration |
| TC-019 | FR-009, FR-004, UC-002 | integration |
| TC-020 | FR-017, UC-005, UC-006 | unit (supervisor) |
| TC-021 | FR-012, FR-011, UC-005 | integration |
| TC-022 | FR-018, UC-010 | unit (docs) |
| TC-023 | FR-018, UC-010 | unit (docs) |
| TC-024 | FR-018, UC-010 | unit (docs) |

(FR-NNN stands for FR-MERGEUPDATE-NNN, UC-NNN for UC-MERGEUPDATE-NNN.)

## Cases

### TC-001 Behind branch without conflict is updated, checked and merged
- Covers: FR-MERGEUPDATE-001, -003, -006, -007, -008; UC-MERGEUPDATE-001.
- Level: integration.
- Given: a ready pull request; `main` has one new commit adding `docs/other.txt` that the branch lacks; checks of the head commit are green after the push; the suite passes.
- When: the merge stage runs.
- Then: the branch (on origin) contains a merge commit with `main` as parent and `docs/other.txt`; the suite ran once after the update, before the checks were read; the merge request was sent only after that, with the updated head's checks; the run ends at done; no review stage ran; the state's conflict resolution count is 0 (unchanged); no conflict comment is posted.
- Corner cases: the checks are read for the new head commit, not the old one (the stub reports red for the old head and green for the new one; the merge happens).

### TC-002 Branch not behind is merged exactly as before
- Covers: FR-MERGEUPDATE-003; UC-MERGEUPDATE-001 A1.
- Level: integration.
- Given: a ready pull request whose branch contains the head of `main`.
- When: the merge stage runs.
- Then: no merge commit is created and no push of the branch happens (origin's branch head equals the head before the run); no extra suite run is added by the update; the merge request is sent and the run ends at done, as in the existing merge tests.

### TC-003 Conflict is resolved, reviewed once more and merged
- Covers: FR-MERGEUPDATE-001, FR-MERGEUPDATE-004, FR-MERGEUPDATE-005, FR-MERGEUPDATE-011, FR-MERGEUPDATE-012, FR-MERGEUPDATE-015; UC-MERGEUPDATE-002.
- Level: integration.
- Given: `main` and the branch changed different blocks of `src/cart.txt` in a way that conflicts (a three-way text conflict in a non-locked file); the merge agent keeps both sides; count is 0.
- When: the merge stage runs to the end (suite and checks green, review and triage find nothing blocking).
- Then: the merge agent was given exactly `src/cart.txt`; the file on origin holds both sides' lines; the state's conflict resolution count is 1 after the update and still 1 after the whole run; one review round ran on the updated branch with triage before the merge request; one comment on the issue and one on the pull request each list `src/cart.txt`, its causing base commit (short hash and subject, literal from the test's commit) and the resolution; the run ends at done.
- Corner cases: the count survives a relaunch (the state file is read again by a second `factory run` in TC-021).

### TC-004 A review finding after an agent resolution sends the change through implement again
- Covers: FR-MERGEUPDATE-009, -010; UC-MERGEUPDATE-002.
- Level: integration.
- Given: as TC-003, but the review round on the updated branch raises a blocking finding.
- When: the merge stage runs.
- Then: the change goes back to implement with the finding; the pull request is not merged in that run; the review round counted as one round in the state (rounds value is the literal expected number).

### TC-005 A refused merge request, then behind, is cured by an update
- Covers: FR-MERGEUPDATE-002, -001, -004; UC-MERGEUPDATE-003.
- Level: integration.
- Given: at the merge stage the branch is not behind when the checks are read; the stub's first merge request fails with a not-mergeable/base-moved error and, after that failure, `main` has a new commit (the branch is now behind).
- When: the merge stage runs.
- Then: no `merge-failed` stop; the branch is updated from `main` and pushed; the suite and the checks of the new head run; the merge request is then sent again and succeeds; the run ends at done.
- Corner cases: the update with a conflict in this flow follows the same rules (the merge agent is called, count goes to 1).

### TC-006 Merge failure while not behind stops with merge-failed
- Covers: FR-MERGEUPDATE-016; UC-MERGEUPDATE-003, -008.
- Level: integration.
- Given: the merge request fails (branch protection message); the branch is not behind `main` after the failure.
- When: the merge stage runs.
- Then: the run stops with `factory:needs-human` and reason `merge-failed`; the comment carries the stub's error text; no merge commit was made; the count is unchanged.

### TC-007 Other merge failure while the branch is behind-free stops as today; no update loop
- Covers: FR-MERGEUPDATE-016, -003; UC-MERGEUPDATE-008.
- Level: integration.
- Given: the merge request fails with "required status check is expected" (branch protection) although the branch is up to date.
- When: the merge stage runs twice (the second after the owner relabels).
- Then: each run stops with `merge-failed`; the merge request stub was called once per run (no retry loop, no update attempt).

### TC-008 The suite fails after the update
- Covers: FR-MERGEUPDATE-006; UC-MERGEUPDATE-004.
- Level: integration.
- Given: a behind branch; after the merge the suite stub exits 1 and prints a last line `FAIL cart totals` among 200 lines of output.
- When: the merge stage runs.
- Then: the state is back at `implement`; the blocking findings contain `FAIL cart totals` and are limited to the end of the output (the first output line is absent); the merge request was never sent; the update is pushed to origin.

### TC-009 A check of the updated head fails
- Covers: FR-MERGEUPDATE-007, FR-MERGEUPDATE-008; UC-MERGEUPDATE-004.
- Level: integration.
- Given: a behind branch; suite passes; the check named `build` on the new head ends failed.
- When: the merge stage runs.
- Then: the outcome is the one the existing checks rules give for a failed check (same as the existing red-check test: back to implement with the check named `build` in the findings); no merge request was sent.

### TC-010 Waiting for the checks of the updated head
- Covers: FR-MERGEUPDATE-007, -008; UC-MERGEUPDATE-001, -004.
- Level: integration.
- Given: a behind branch; the stub reports the new head's checks pending twice, then green; and a second variant with no checks at all.
- When: the merge stage runs.
- Then: the merge request is sent only after the green report (stub call order: checks pending, pending, green, merge); in the no-check variant the merge request is sent straight after the suite passes.

### TC-011 Third conflict stops for the owner before resolving
- Covers: FR-MERGEUPDATE-013, -011, -012; UC-MERGEUPDATE-005.
- Level: integration.
- Given: the state's conflict resolution count is 2; the branch is behind with conflicts in `src/cart.txt` and `src/tax.txt`, caused by two base commits with known subjects.
- When: the merge stage runs.
- Then: stop with `factory:needs-human`, reason `merge-conflict`; the comment names `src/cart.txt` and `src/tax.txt`, each with its causing commit's short hash and subject; the merge agent was never called; no merge commit, `main` not merged, working tree clean, no merge in progress; the count is still 2.

### TC-012 A conflict-free update at count 2 is not stopped, and does not change the count
- Covers: FR-MERGEUPDATE-011, -012; UC-MERGEUPDATE-005.
- Level: integration.
- Given: count 2, branch behind without conflicts.
- When: the merge stage runs.
- Then: the branch is updated and merged; the count is still 2.

### TC-013 Locked test file changed by a side stops with its kind and file
- Covers: FR-MERGEUPDATE-014, -011; UC-MERGEUPDATE-006.
- Level: integration.
- Given: both the branch and `main` changed the same existing line of the locked file `tests/cart.test.sh`; count 1.
- When: the merge stage runs.
- Then: stop with `merge-conflict`; the comment states the kind `locked test` and names `tests/cart.test.sh`; nothing committed, tree clean, no merge in progress; the count is still 1.

### TC-014 Locked test file removed or not a text conflict stops as locked test
- Covers: FR-MERGEUPDATE-014; UC-MERGEUPDATE-006.
- Level: integration.
- Given: `main` deleted `tests/cart.test.sh`, which the branch modified (delete/modify conflict, not a three-way text conflict).
- When: the merge stage runs.
- Then: stop with `merge-conflict`, kind `locked test`, file `tests/cart.test.sh`; nothing committed.

### TC-015 Sensitive file conflict stops
- Covers: FR-MERGEUPDATE-014; UC-MERGEUPDATE-006.
- Level: integration.
- Given: a conflict in a file on the sensitive list (e.g. `.github/workflows/ci.yml`).
- When: the merge stage runs.
- Then: stop with `merge-conflict`, kind `sensitive file`, naming that file; the merge agent was not given it; nothing committed.

### TC-016 Markers left by the merge agent stop the run
- Covers: FR-MERGEUPDATE-014, -004; UC-MERGEUPDATE-006.
- Level: integration.
- Given: a conflict in `src/cart.txt`; the stub merge agent (mode `mergemarkers`) writes conflict markers `<<<<<<<` into it.
- When: the merge stage runs.
- Then: stop with `merge-conflict`, kind `markers left`, naming `src/cart.txt`; nothing committed; the count is unchanged. A variant where the merge agent changes nothing (mode `mergenoop`) ends the same way.

### TC-017 Contradictory block keeps the base side and is flagged
- Covers: FR-MERGEUPDATE-005, -015; UC-MERGEUPDATE-009.
- Level: integration.
- Given: a conflict block in `src/cart.txt` where the two sides set `RATE=10` (branch) and `RATE=12` (base); the stub merge agent keeps the base side and records the file, the block and the reason in the change folder.
- When: the merge stage runs.
- Then: `src/cart.txt` on origin holds `RATE=12` and not `RATE=10`; the change folder holds a record naming `src/cart.txt`, the block and the reason; the issue comment and the pull request comment each flag `src/cart.txt` with the reason; the run goes on (review round runs, then done).
- Corner cases: a file with one contradictory block and one block with both sides kept: only the first is flagged.

### TC-018 No review round left stops, pushes the update, and the next run reviews
- Covers: FR-MERGEUPDATE-010; UC-MERGEUPDATE-007.
- Level: integration.
- Given: the current series of rounds is used up (state rounds at the limit literal from config); branch behind with an agent-resolved conflict.
- When: the merge stage runs, then again after the owner's answer.
- Then: first run: update pushed to origin; stop with `factory:needs-input`, reason too many rounds; no merge request sent. Second run: a review round with a new series (rounds counter restarted, literal) on the updated branch, then triage, and the merge.

### TC-019 No review round without agent-resolved files
- Covers: FR-MERGEUPDATE-009, -004; UC-MERGEUPDATE-002.
- Level: integration.
- Given: a behind branch whose only conflict is an additions-only conflict in a locked test file, which the factory resolves itself; no agent-resolved file.
- When: the merge stage runs.
- Then: both sides' lines kept, the change's first; the merge agent was never called; no review stage ran; the count is 1; the PR is merged.
- Corner cases: the same with a plain conflict-free update: no review (also TC-001).

### TC-020 The supervisor never relaunches merge-conflict
- Covers: FR-MERGEUPDATE-017; UC-MERGEUPDATE-005, -006.
- Level: unit (supervisor, node --test).
- Given: issues labelled `factory:needs-human` with the reason `merge-conflict`, and one with `merge-failed` (as control), the same age.
- When: the supervisor's queue picks what to launch.
- Then: the `merge-conflict` issue is not launched, however many cycles run; the control is handled as today.

### TC-021 The count survives resumed and relaunched runs
- Covers: FR-MERGEUPDATE-012, -011; UC-MERGEUPDATE-005.
- Level: integration.
- Given: a first update with a resolved conflict (count 1); the run is stopped after it (for example by the review round limit) and relaunched; then main moves again with a conflict.
- When: the factory runs the second time.
- Then: the state shows count 1 before the second update and 2 after it; a third conflicting update stops as in TC-011.

### TC-022 WORKFLOW.md describes the branch update
- Covers: FR-MERGEUPDATE-018; UC-MERGEUPDATE-010.
- Level: unit (documentation check, bash).
- Given: `core/docs/WORKFLOW.md`.
- When: the test greps it.
- Then: the merge stage row mentions the branch update and its gate (suite and checks of the updated head); `merge-conflict` appears among the stops of the merge stage; the supervisor section states that `merge-conflict` is not relaunched.

### TC-023 OPERATING.md says what the owner resolves by hand
- Covers: FR-MERGEUPDATE-018; UC-MERGEUPDATE-010.
- Level: unit (documentation check).
- Given: `docs/OPERATING.md`.
- When: the test greps it.
- Then: it lists a third conflict, a locked test changed by a side, a sensitive file, markers left and branch protection as left to the owner; the `merge-failed` causes no longer contain "a conflict".

### TC-024 Changelog fragment
- Covers: FR-MERGEUPDATE-018; UC-MERGEUPDATE-010.
- Level: unit (documentation check).
- Given: the files of `changelog.d/`.
- When: the test searches them.
- Then: one fragment contains exactly the sentence "A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`."

## Coverage check

Full IDs: FR-MERGEUPDATE-004 is proved by TC-003, TC-005, TC-016, TC-019 (conflicts resolved under the FR-BASEMERGE rules); FR-MERGEUPDATE-008 by TC-001, TC-009, TC-010 (merge only after the suite and the updated head's checks are green); FR-MERGEUPDATE-015 by TC-003, TC-017 (comments listing files, causing commits, resolution, flagged contradictory blocks).

FR-MERGEUPDATE-001: TC-001, 003, 005 · 002: TC-005 · 003: TC-001, 002, 007, 012 · 004: TC-003, 005, 016, 019 · 005: TC-003, 017 · 006: TC-001, 008 · 007: TC-001, 009, 010 · 008: TC-001, 009, 010 · 009: TC-003, 004, 019 · 010: TC-004, 018 · 011: TC-003, 011, 012, 013, 021 · 012: TC-003, 011, 012, 021 · 013: TC-011 · 014: TC-013, 014, 015, 016 · 015: TC-003, 017 · 016: TC-006, 007 · 017: TC-020 · 018: TC-022, 023, 024.
