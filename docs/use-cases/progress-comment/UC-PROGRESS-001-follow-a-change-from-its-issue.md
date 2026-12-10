# UC-PROGRESS-001: Follow a change from its issue

**Covers:** FR-PROGRESS-001, FR-PROGRESS-002, FR-PROGRESS-003, FR-PROGRESS-004, FR-PROGRESS-005, FR-PROGRESS-006, FR-PROGRESS-007, FR-PROGRESS-012, FR-PROGRESS-018

## Actor

Owner.

## Preconditions

- An issue the owner labels for the factory, in GitHub Actions. It has no progress comment yet.

## Main flow

1. The owner labels the issue. The factory run starts.
2. The factory posts one progress comment on the issue, starting with `<!-- agent-factory -->`. The issue body is not changed.
3. The comment lists every stage in workflow order, with `🔄 **spec** attempt 1 · round 1` and the other stages `⬜` pending. `split` is listed only when the project declares components.
4. As the change advances, the factory edits the same comment. A passed stage becomes `✅` and its name links to its stage group in the `Factory` step log of the run.
5. The owner clicks the running stage and the Actions log opens at its section, live. Only that stage is running; its attempt and round are those of its stage group.
6. When the change is merged, every stage that ran shows `✅`, and the others are skipped.

## Alternative and error flows

- **2a. The issue is labelled `factory:small`:** `usecases` and `techspec` show struck through with `small change`; the other stages are listed as usual.
- **2b. A skip applies by configuration, to a component without a system, or to a split change:** the stage is struck through with its reason, decided by the run's own rules.
- **2c. A skip cannot be decided yet** (the components before `techspec`, the feature path before `spec` passes): the stage shows `⬜` until it is known.
- **4a. A stage needs another attempt:** the running line shows the new attempt number, for example `🔄 **implement** attempt 2 · round 1`.

## Postconditions

- The issue carries exactly one progress comment. At most one stage line shows as running.
