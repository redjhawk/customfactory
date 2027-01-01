# Technical specification: the issues not launched are listed when no place is free

Functional specification: `functional.md` (FR-HELDLIST-001 to -016). Test cases: `docs/changes/2026-12-31-2025-issue-277-271-list-the-held-issues-when-no-place/testcases.md`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: changed.
- **Documentation** (`core/docs/WORKFLOW.md`, `docs/OPERATING.md`) and **changelog** (`changelog.d/`): changed.
- **Other tiers** (bash scripts, stage prompts, skills, installer, API contract, persistence, schema): not affected. No state is stored, no migration, no new data; nothing is deleted. The change reads the same GitHub data as today and writes nothing more.

## Design

Today `main()` plans the new issues (`planQueue`, awaited walk, request lookup) only inside `if (free > 0)`. With no free place the pass lists only `listed.skipped` and `fresh.skipped`. The change plans the queue in every pass and decides afterwards whether anything can be launched.

In `main()` of `core/bin/supervisor.mjs` (the block `if (free > 0) { ... }` near line 1489):

1. Run the planning (`lookupRequests`, `awaitedIssues`, `planQueue`, `waitersSuffix`, `awaitedReason` for silent awaited issues) in every pass, not only when `free > 0`. Planning is read-only (FR-HELDLIST-012). `launchable = free > 0` (free is already 0 while `limited`, and with `FACTORY_MAX_ACTIVE=0`).
2. When `launchable` is false, the ready issues (`plan.candidates`) are not candidates: move them to `left` with the reason `limited ? 'waiting for the usage limit' : 'no free place'` (FR-HELDLIST-004 to -006, -011), set `candidates = []`, and skip `subIssueOrder` (no per-request sub-issue reads for the order). Ready awaited issues take the same reason, and the existing `waitersSuffix` mapping then appends `; #A, #B wait for it` to every awaited line, ready or held (FR-HELDLIST-007). Held issues keep the reason `planQueue` gives (FR-HELDLIST-003).
3. `left` is sorted by issue number, numerically, after the merge (`byNumber`), so ready and held lines are mixed in number order (FR-HELDLIST-001, -002, -008). Each issue is in exactly one of `candidates` or `left`; `planQueue` already guarantees this.
4. With `candidates` empty, the existing code runs no probe (`candidates.length > 0 || openInfraIssue(repo)` stays: the infra-issue branch is unchanged), no ranking agent and builds no `; order ...` suffix. The queue line is already `queue: ${busy} of ${max} in development` plus `, waiting for the usage limit` (FR-HELDLIST-009).
5. With `launchable` true nothing changes: candidates go to `rank`/`launchQueue`, no `no free place` line (FR-HELDLIST-010).
6. `aiLines` and `focusLines` (request lines) stay computed only when `launchable`, as today; they are out of scope.

Failure handling (FR failure flows): the readers already isolate errors (`awaitedReaders` with `onError`, `blockersOf`, `requestLookup`); running them in a full pass adds no new failure path, and the pass must not fail because of them. If the existing readers throw for an issue, the issue gets the line it gets with a free place. Verify in TC-014 that no reader error aborts the pass; if `requestLookup` or `blockersOf` can throw out of `main()` today in the free case, the same behaviour applies, so no new handling is added.

Dry run: `dryRun` already skips writes (`relaunch`, `launchIssue`, ...); the new lines come from the same code path, so `--dry-run` prints the same lines (FR-HELDLIST-013). The probe is `dryRun`-marked as probed already.

Concurrency: none; one pass, sequential. Compatibility: the `not launched` line format (`#N<TAB>not launched<TAB>reason`) is unchanged; only more lines appear in full passes. Lines of ended waits and update retries are unchanged (FR-WAITPLACE, FR-UPDRETRY).

Cost: a full pass now makes the reads of a free pass (request lookup, blockers, awaited walk), but not the ranking agent, the probe or the sub-issue order reads.

Refactoring: none beyond extracting nothing; keep the change to the block above. Risk: low; the launch decision (`free`, `candidates` when launchable) is untouched.

## Technical IDs

| TS | Maps to | Content |
|---|---|---|
| TS-HELDLIST-001 | FR-HELDLIST-001, -002, -003, -008 | Plan the queue in every pass; merge ready (as `left`) and held issues; sort by number |
| TS-HELDLIST-002 | FR-HELDLIST-004, -005, -006, -011 | Reason for ready issues: usage limit if `limited`, else `no free place` |
| TS-HELDLIST-003 | FR-HELDLIST-007 | `waitersSuffix` on every awaited line |
| TS-HELDLIST-004 | FR-HELDLIST-009, -010 | No candidates, probe, ranking or order when nothing can launch; unchanged with a free place |
| TS-HELDLIST-005 | FR-HELDLIST-012, -013 | Read-only planning; dry run uses the same path |
| TS-HELDLIST-006 | FR-HELDLIST-014, -015, -016 | Documentation and changelog fragment |

## Files to change

- `core/bin/supervisor.mjs`: the block in `main()` described above (TS-001 to -005); update the header comment about when new issues are considered if it says only with a free place.
- `core/docs/WORKFLOW.md`, section *Supervisor and repair*: the issues not launched are listed also when no place is free or during a usage limit; reasons `no free place` and `waiting for the usage limit` (FR-HELDLIST-014).
- `docs/OPERATING.md`: meaning of `no free place`, `waiting for the usage limit` and `#A, #B wait for it`, next to the other summary reasons (FR-HELDLIST-015).
- `changelog.d/<name>.md`: fragment with the sentence of FR-HELDLIST-016, in the format of the existing fragments.
- `tests/supervisor-held-issues.test.sh`: new, implements TC-001 to TC-016 (fake `gh` and `claude` as in `tests/supervisor-awaited-issue.test.sh`).
- Existing tests that expect no `not launched` lines in a full pass (check `tests/supervisor-awaited-issue.test.sh`, `tests/supervisor-priority.test.sh`, `tests/supervisor-focus-waits.test.sh`, `tests/supervisor-waiting-place.test.sh`, `tests/supervisor.test.mjs`) are adapted only where the new lines change their expectations.

## Test mapping

| TC | Test file |
|---|---|
| TC-001 to TC-016 | `tests/supervisor-held-issues.test.sh` |
| TC-017, TC-018 | review by the review stage; fragment format checked by the existing changelog checks in `tests/`. No test pins documentation wording (#295). |

## Manual follow-ups

None. All files are inside the paths the code stages may edit.
