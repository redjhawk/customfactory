# Progress comment: technical specification

Functional specification: [functional.md](functional.md). Issue #87 (part of #85). Builds on the stage groups of #86 (`docs/specifications/run-log-groups/technical.md`, already on the base branch).

## Tiers

- **Bash scripts (`core/bin`)**: affected. See Design.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected. It classifies a trusted comment with the factory marker and no stop or supervisor marker as kind `factory`, which `decide` ignores; the progress comment is such a comment (FR-PROGRESS-011, FR-PROGRESS-017).
- **Workflow templates (`templates/github/workflows/factory.yml`)**: not affected. Its comment trigger already ignores bodies containing `<!-- agent-factory -->` (line 28), which the progress comment carries.
- **Prompts, skills**: not affected.
- **Persistence**: the comment itself (see Data). No file in the repository, no `state.json` key, no migration, nothing to roll back: deleting the comment only makes the next update post a new one with the stages known from `state.json`.
- **API contract**: none (the project has no contract file; one component).
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `CHANGELOG.md`.

## Design

### New file `core/bin/progress.sh`

Sourced by `factory.sh` right after `lib.sh`. Functions never `exit` and always return 0 (FR-PROGRESS-016).

#### Data

The comment is the store, so a resumed or relaunched run, on any machine, continues from it. Body layout:

```
<!-- agent-factory -->
<!-- factory-progress {compact JSON} -->
## Progress of this change
### Round 1
<stage lines, each ending with two spaces (a Markdown line break)>
### Round 2 · back to implement after triage
<stage lines>
```

The second line is the progress marker: the progress comment of an issue is the latest comment whose first line is `<!-- agent-factory -->` and second line starts with `<!-- factory-progress ` (never "the last factory comment": FR-PROGRESS-002, TC-031). It never contains `<!-- factory-stop`. In the JSON every `<` and `>` is written `<` and `>`, so output quoted in it cannot close the HTML comment.

JSON (`v` is 1):

```json
{"v":1,"sections":[{"heading":"Round 1","from":"spec","stages":[
  {"name":"spec","state":"passed","attempt":1,"round":1,"run":"1001","url":"https://github.com/acme/app/actions/runs/1001","reason":"","detail":""}]}]}
```

- `state`: `pending`, `running`, `passed`, `failed`, `stopped`, `skipped`. `reason` is the failure reason (`gate failed`, `blocked`, `usage limit`, `error`) or the skip reason; `detail` is the last lines of the gate's output (failed stages only). `attempt` and `round` are set from `group_name` when the stage starts. `run` and `url` are empty for a stage run locally or not yet run.
- The last section is the current one. Each section lists the stages from `from` to `merge` in workflow order (`split` only when `components_declared`).
- Size: `detail` is at most 30 lines of at most 300 characters; when the rendered body exceeds 60000 characters (the comment limit is 65536) the details are cut to 10 lines.

#### Functions

- `progress_render`: JSON on stdin, Markdown on stdout, pure (unit tests TC-004, TC-021, TC-033). Line formats, with `L` = `[name](url)` when `url` is set, else `name`:
  - pending `⬜ name`; running `🔄 **L** attempt <a> · round <r>`; passed `✅ L`; failed `❌ L <reason>`; stopped `⏸ L`; skipped `~~name~~ <reason>` (never linked).
  - A failed stage with a `detail` is followed by a blank line and `<details><summary>Last lines of the output</summary>`, a blank line, the lines in a fenced block (fence longer than the longest backtick run of the lines), a blank line and `</details>`; no `open` attribute (FR-PROGRESS-010).
  - At most one `🔄` line in the whole body: if the JSON has several running stages, only the last one (latest section, latest stage) renders as running, the others as `⏸`. Tests strip trailing whitespace when comparing lines.
- `progress_apply <jq filter> [--arg ...]`: the one write path. In a subshell with `set +e`: reads the comments of the issue, finds the progress comment, applies the filter to its JSON (or to an initial JSON when there is none), renders, then PATCHes or POSTs. Returns 0 always; on any failure it logs one line `progress comment: could not update it (<first line of the error>)` (FR-PROGRESS-016). Does nothing when `FACTORY_PUSH` is not 1 (FR-PROGRESS-015, TC-026). `gh` calls (the stub `gh` of the tests answers exactly these):
  - read: `gh api "repos/$REPO/issues/$ISSUE/comments" --paginate` (JSON array with `id`, `body`);
  - create: `gh api "repos/$REPO/issues/$ISSUE/comments" -X POST -F body=@-` (body on stdin);
  - edit: `gh api "repos/$REPO/issues/comments/<id>" -X PATCH -F body=@-`.
  The functions do nothing before `progress_start` (`PROGRESS_STARTED`), so a run that dies before it (an unknown stage) posts nothing.
  Every update reads before it writes, so a deleted comment is posted again (TC-028) and an edit failure of a vanished comment (404) falls back to a post. Posting or editing a comment never starts a run (FR-PROGRESS-017): the body has the factory marker and no `/factory` command. The issue body is never read for writing and `gh issue edit --body` is never called (FR-PROGRESS-001).
- `progress_run_url`: `$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID` when `GITHUB_ACTIONS=true` and the id is set, else empty. GitHub has no URL for a log group, so the link targets the run's page, where the `Factory` step holds the stage's group; a stage with several attempts has one link, set at every attempt (latest wins; FR-PROGRESS-012, TC-016).
- `progress_start`: called once before the main loop (after the unknown-stage check, `refresh_issue_context` and the `SMALL_CHANGE` read, so an unknown stage posts nothing: TC-029). It loads the comment (or builds the first section: stages from `spec`, or from the state's stage), then reconciles with `state.json`: stages before the state's stage that are not skipped become `passed` (no link when none was recorded, e.g. an issue started before this feature), a `running` line left by a run that died is settled (`stopped`), and when the state's stage is already `passed` in the last section while a later stage has run, the owner moved the change back by hand: a new section starts (`Round <r> · back to <stage>`, with the cause a stop recorded for that stage in the JSON's `back` field, else no cause). Then `progress_refresh`.
- `progress_refresh`: for every `pending` stage of the last section computes `skip_reason` (below) and sets `skipped` with it; a stage that is `skipped` but no longer is (label removed, configuration changed) goes back to `pending`. Passed, running, failed and stopped stages are never touched (TC-007). Called by every other function.
- `progress_running <stage> <attempt>`: the stage becomes `running` with `group_name`'s attempt and round, `url` from `progress_run_url`, `run` the run id, empty `reason` and `detail`; any other running stage becomes `passed` (a stage never stays running behind the next one). Called by `group_open` (lib.sh, only `if declare -F progress_running`), so every group, attempt 1 from the main loop and the retries of `run_stage` and `stage_implement`, updates the comment and its numbers are those of the group (FR-PROGRESS-007, TC-008).
- `progress_stage_end <stage>`: called by the main loop after `run_hook after`: a `running` line becomes `passed`, or `skipped` with its reason when `skip_reason` skips it (a `verify` stage that found `no-feature-path.md` and recorded it), then `progress_refresh` (FR-PROGRESS-004, FR-PROGRESS-005).
- `progress_back <stage> [cause]`: called by `goto_stage` after `state_set`: the current section's running stage becomes `passed`, its pending stages become `skipped` with `not reached`, and a new section starts at `<stage>`: heading `Round <r> · back to <stage>` plus ` after <cause text>`; `r` is the stage's round from the new state (`stage_round`, below). Causes and their text: `triage` → `after triage`, `test-problem` → `after a test problem`, `verify` → `after verify`, `checks` → `after the pull request's checks` (FR-PROGRESS-014).
- `progress_back_later <stage> <cause>`: called by `stop_back` in `factory.sh`, for a stop that moves the change back (verify failing again, a test problem reported again, the last review round, the checks failing again). It records `back: {stage, after}` in the JSON and starts no section, so the stopped stage stays `⏸` in the current section (FR-PROGRESS-009, TC-011); the resumed run's `progress_start` starts the section with that cause, and drops `back` (FR-PROGRESS-014).
- `progress_stop <reason>`: called by `stop_for_user` and `report_failure` before they post the stop comment (FR-PROGRESS-011, TC-013). The running stage (when none is running, nothing changes: TC-029) becomes `failed` or `stopped` by the stop table, with the reason text; `detail` from `PROGRESS_DETAIL` (set before `stop_for_user`, then cleared) for `gate` and `security`. Reason → state: `gate`, `security` → failed `gate failed`; `blocked-env`, `dependency`, `waiting-issue`, `base-bug`, `contract` → failed `blocked`; `usage-limit` → failed `usage limit`; `error`, `agent-limit` → failed `error`; every other reason (`questions`, `declined`, `test-problem`, `verify`, `max-rounds`, `checks`, `feature-path`, `sensitive`, `one-way`, `merge-conflict`, `merge-failed`) → stopped, no reason.
- `progress_finish`: called when the loop reaches `done`: `progress_refresh`, then the stages still pending (a split parent's stages after `split` get `built in the sub-issues` from `skip_reason`; anything else) are `skipped` with `not reached`; no stage is running (FR-PROGRESS-018, TC-022, TC-023).
- `progress_settle`: called by the INT/TERM trap: a `running` line becomes `stopped`. The EXIT trap's `report_failure` calls `progress_stop` with `FAIL_REASON`, which covers `die`, crashes and usage limits.

#### Skip reasons: one source of truth

`skip_reason <stage>` is added to `lib.sh` and `stage_skipped` stays. It prints the reason and returns 0 when the run skips the stage, 1 when it does not or when this is not known yet. First match in the table order of the functional specification:

1. `usecases`, or `techspec` without components, with `stage_skipped` true because `SMALL_CHANGE=1` → `small change`; `usecases`, `techspec`, `verify` named in `FACTORY_SKIP_STAGES` → `skipped by configuration`.
2. `split` when `state.json` has a `components` array of length ≤ 1, or the project declares no components → `no split`; unknown (returns 1) while `components` is absent in a project with components and the state's stage is `spec`, `usecases` or `techspec`; past them, an absent `components` is `no split` (checked after rule 5).
3. `verify` when `verify_enabled` is false for a reason other than configuration → `no system to verify`.
4. `verify` when `$CHANGE_DIR/no-feature-path.md` is non-empty → `no feature path`; unknown before `spec` has passed.
5. `spec`, `usecases`, `techspec`, `split` when `split_parent` is set → `in the split change #<parent>`.
6. every stage after `split` when `components` has more than one entry and `split_parent` is empty → `built in the sub-issues`.

`next_stage` and the main loop's skip `case` (for `usecases`, `techspec`, `split`, `verify`) are changed to call `skip_reason` through `run_skips` in `factory.sh`, which leaves out `no feature path` because `stage_verify` records that one itself, and keeps the run's own rule for `split` (skipped whenever `components` has no more than one entry, absent included, since `next_stage` decides it while the state's stage is still before `split`), instead of repeating the rules (so the comment and the run cannot disagree: FR-PROGRESS-005); their behaviour and log lines stay as they are, including the `verify: component ... has no project_start` line. `verify_enabled` is evaluated for the no-component case with `FACTORY_COMPONENTS` unset and no `project_start` → `no system to verify` (TC-033).

### Changes in existing code

- `lib.sh`: `stage_round <stage>` extracted from `group_name` (the round of the stage from `state.json`), used by `group_name` and `progress_back`; `group_open` calls `progress_running "$1" "$2"` after printing its header; `skip_reason`.
- `factory.sh`:
  - source `progress.sh`; call `progress_start` before the main loop; `progress_stage_end "$stage"` after `run_hook after` and before `group_close`; `progress_finish` when the loop breaks on `done`; `--until` break only `progress_refresh`.
  - `goto_stage <stage> <message> [cause]`: calls `progress_back` after `set_stage_label`. Callers pass the cause: `test-problem`, `triage`, `verify`, `checks`.
  - `stop_back <stage> <cause>`: `state_set stage` and `progress_back_later`, before `stop_for_user`, in the four stops that move the change back (verify again, test problem again, max rounds, checks again).
  - `stop_for_user`: `progress_stop "$2"` right after `group_close` and before the stop comment. `gate_failed`, the implement gate stop (716) and the security stop (1071) set `PROGRESS_DETAIL` to the last 30 lines they already quote, through `gate_log`.
  - `report_failure`: `progress_stop "$FAIL_REASON"` before the stop comment; the INT/TERM trap calls `progress_settle`.
- Failure handling: all of the above are plain calls; none can fail the run (`progress_apply` swallows errors, logs once per failed update, and the next update retries from the comment as it is: TC-027).

### Concurrency, compatibility

One run per issue at a time (the workflow's concurrency group); reviewers run in the background but only the main process updates the comment. Two runs overlapping by mistake could overwrite each other's edit; the next update reconciles from `state.json`, so this is accepted. Old comments and issues without a progress comment need no migration. Stop comments, labels and exit statuses are unchanged. A run with `--no-push` or no `gh` auth only logs the failure lines (none for `--no-push`).

## Refactoring

- `skip_reason` replaces the duplicated skip rules in `next_stage` and the main loop. Reason: FR-PROGRESS-005 asks that the comment follows the run's own rules, never a hand-kept list. Scope: those two places and `lib.sh`. Risk: a changed skip would change a run; mitigated by the existing tests (`tests/e2e.test.sh`, `tests/factory-flow.test.sh` if present) and TC-005 in both directions.
- `stage_round` extracted from `group_name`: no behaviour change (TC-004, TC-011 of `tests/log-groups.test.sh` keep passing).

## Files to change

- `core/bin/progress.sh` (new)
- `core/bin/lib.sh`: `stage_round`, `skip_reason`, `group_open` call.
- `core/bin/factory.sh`: as listed above.
- `core/docs/WORKFLOW.md`: section "The progress comment": six states and their lines, links to the run, one comment edited and never repeated, new sections when the change goes back, stop reasons, local runs without links.
- `docs/OPERATING.md`: following a change and finding a failure from the issue (the `❌` line, the collapsed output, the run link).
- `CHANGELOG.md`: entry in the newest unreleased section.
- `tests/progress-comment.test.sh` (new), `tests/e2e.test.sh` (a scenario for TC-034), `tests/helpers` or a copy of the stub harness of `tests/log-groups.test.sh` (not a test file; may be shared).

## Test files per test case

| TC | File |
|---|---|
| TC-004, TC-021, TC-033 | `tests/progress-comment.test.sh` (unit: source `core/bin/progress.sh`, `progress_render` on literal JSON) |
| TC-005 | `tests/progress-comment.test.sh` (unit/integration: `skip_reason` with each input, and the rendered comment) |
| TC-001–003, TC-006–020, TC-022–031 | `tests/progress-comment.test.sh` (integration: real `factory run`, stub `gh` and `claude`, bare origin) |
| TC-030 | `tests/progress-comment.test.sh` (stub run: no run launched; `classify` by `node` is not needed: the template condition is read with `grep`) |
| TC-032 | `tests/progress-comment.test.sh` (static: keywords in WORKFLOW.md, OPERATING.md, CHANGELOG.md) |
| TC-034 | `tests/e2e.test.sh` (full-run scenario) |

## Technical IDs

- **TS-PROGRESS-001** (comment as store, marker and JSON, find by form, single write path with read-before-write, POST/PATCH calls): FR-PROGRESS-001, FR-PROGRESS-002, FR-PROGRESS-011, FR-PROGRESS-017.
- **TS-PROGRESS-002** (`progress_render`: formats, details block, one running line): FR-PROGRESS-004, FR-PROGRESS-007, FR-PROGRESS-010, FR-PROGRESS-003.
- **TS-PROGRESS-003** (`skip_reason`, shared with `next_stage` and the main loop, `progress_refresh`, pending until known): FR-PROGRESS-005, FR-PROGRESS-006, FR-PROGRESS-018.
- **TS-PROGRESS-004** (`progress_running` in `group_open`, `progress_stage_end`, `progress_finish`): FR-PROGRESS-007, FR-PROGRESS-008, FR-PROGRESS-018.
- **TS-PROGRESS-005** (`progress_stop`, `PROGRESS_DETAIL`, `progress_settle`, stop table): FR-PROGRESS-008, FR-PROGRESS-009, FR-PROGRESS-010, FR-PROGRESS-011.
- **TS-PROGRESS-006** (run URL per stage, kept across runs, none locally): FR-PROGRESS-012, FR-PROGRESS-013, FR-PROGRESS-015.
- **TS-PROGRESS-007** (`progress_back`, sections, headings, `not reached`, manual move): FR-PROGRESS-014.
- **TS-PROGRESS-008** (errors logged on one line, never fatal; `--no-push`): FR-PROGRESS-015, FR-PROGRESS-016.
- **TS-PROGRESS-009** (documentation and changelog): FR-PROGRESS-019.

## Manual follow-ups

None required. The workflow template already ignores comments with the factory marker; no permission change is needed because the factory's token already posts comments (`gh issue comment`), and editing its own comment uses the same issue-write permission.
