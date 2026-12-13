# The stages of a change in a progress comment on its issue

## Purpose

Today an issue in the factory shows only its `factory:<stage>` label, and a stop comment when a run stops. The owner cannot see from the issue which stages the change will go through, which one is running, how the earlier ones ended, or where their logs are. The factory must keep one progress comment on the issue that lists every stage of the change with its state, links each stage that ran to its stage group in the Actions log, and says why a stage failed. Use case 2 of #85; it builds on the stage groups of #86 (`docs/specifications/run-log-groups/functional.md`).

## Actors

- **Owner**: follows a change from its issue, and opens a stage's log from there.
- **Factory**: runs the stages of one issue (`factory run`), in GitHub Actions or locally, and keeps the progress comment.

## Definitions

- **Progress comment**: the one comment the factory keeps on an issue to show the stages of its change and their states. It starts with the factory's comment marker `<!-- agent-factory -->`, like every factory comment.
- **Stage line**: one line of the progress comment, for one stage of one section.
- **Section**: one ordered list of stage lines. The first section lists every stage of the change; each time the change goes back to an earlier stage, a new section starts at that stage.
- **Stage states** and how their line reads:

  | State | Line |
  |---|---|
  | pending | `⬜ <stage>` |
  | running | `🔄 **<stage>** attempt <a> · round <r>` |
  | passed | `✅ <stage>` |
  | failed | `❌ <stage>` followed by its failure reason |
  | stopped waiting for the owner | `⏸ <stage>` |
  | skipped | `~~<stage>~~` followed by its skip reason |

  `<stage>` is the stage's name as in the stage table of the workflow; `<a>` and `<r>` are the attempt and round of its stage group name (FR-LOGGROUP-002). A passed, failed or stopped line also shows the stage's duration in parentheses right after `<stage>`, for example `❌ implement (12m) gate failed` (FR-RUNSUMMARY-010, `docs/specifications/run-summary/functional.md`).

## Scope

- Every `factory run` of one issue, in GitHub Actions and locally, from whichever stage it starts or resumes, including runs relaunched by the supervisor.

## Exclusions

- Progress of `repair` and `tickets` runs (a later issue).
- The Actions job summary (the next use case of #85).
- The issue body, the stop comments and the `factory:<stage>` labels: they stay as they are.
- A run with `--no-push`, which keeps its state local: like the stop comment, it posts and edits no progress comment.

## Behaviour

### One comment, edited

- When a run starts on an issue that has no progress comment, the factory posts one. Every later change of a stage's state edits that comment, in this run and in every later run of the issue (resumed, relaunched by the supervisor, or started by hand). The factory never posts a second progress comment on an issue that has one.
- The comment is updated when the run starts, when a stage attempt starts, when a stage passes or is skipped, when the change goes back to an earlier stage, and when the run stops or ends.

### The stages listed

- The first section lists the stages of the change in the order of the workflow: `spec`, `usecases`, `testcases`, `techspec`, `split`, `tests`, `implement`, `verify`, `pr`, `review`, `triage`, `merge`.
- `split` is listed only when the project declares components (`FACTORY_COMPONENTS`); a project without components never has that stage, and its comment does not list it.
- Every other stage of the list is shown, either with a state or as skipped. Which stages are skipped, and why, follows the rules the run itself uses to skip them; nothing is listed or struck through by hand. The skip reasons:

  | Stage | When the run skips it | Reason shown |
  |---|---|---|
  | `usecases`; `techspec` when the project declares no components | the issue carries the small-change label (`factory:small`) | `small change` |
  | `usecases`, `techspec`, `verify` | `FACTORY_SKIP_STAGES` names it | `skipped by configuration` |
  | `split` | the technical specification binds the change to one component | `no split` |
  | `verify` | the change's component has no system to start (no `project_start`), or a project without components has none | `no system to verify` |
  | `verify` | the specification stage wrote no feature path (`no-feature-path.md`) | `no feature path` |
  | `spec`, `usecases`, `techspec`, `split` | the change is one component's part of a split change, which starts at `testcases` | `in the split change #<parent>` |
  | every stage after `split` | the change was split; each component is built in its own sub-issue | `built in the sub-issues` |

- A skip that depends on something not known yet (the components of the change before `techspec`, the feature path before `spec` passes) shows the stage as pending until it is known.
- When several reasons apply, the first in the table above is shown.
- The small-change label is read at the start of each run, as the run does; stages that already passed stay passed.

### States

- Only one stage line is running at a time, in the whole comment. When the run stops or ends, no stage line is running.
- A running stage shows its attempt and round, the same numbers as its stage group in the log: `🔄 **implement** attempt 2 · round 1`.
- When a run stops at a stage, that stage's line becomes failed or stopped waiting for the owner, depending on why the run stopped:

  | Why the run stopped | State | Failure reason shown |
  |---|---|---|
  | a gate failed after the last attempt (`gate`), or the security scan failed (`security`) | failed | `gate failed` |
  | a blocked report: environment, dependency, another issue, a base bug, a contract gap (`blocked-env`, `dependency`, `waiting-issue`, `base-bug`, `contract`) | failed | `blocked` |
  | a usage limit (`usage-limit`) | failed | `usage limit` |
  | an error, a crash or an agent that reached its turn limit or budget (`error`, `agent-limit`) | failed | `error` |
  | any other stop: questions, a declined request, a test problem again, verify again, too many rounds, the pull request's checks, a feature path the verifier cannot run, sensitive files, a one-way door, a merge conflict, a failed merge | stopped waiting for the owner | none |

- A failed stage whose gate failed also shows, under its line, a collapsed block (closed by default) that holds the last 30 lines of the gate's output, the same lines the stop comment quotes.
- The stop comment is still posted as today, after the progress comment is updated.
- When a later run resumes the stopped stage, its line becomes running again, in the same section, and loses its failure reason and block.
- When the change is merged, every stage line that ran is passed, and the others are skipped.

### Links

- In GitHub Actions, each stage line that ran (running, passed, failed, stopped) links its stage name to the log of the run that ran it, at that stage's stage group in the `Factory` step; for a stage with several attempts, the group of its latest attempt.
- A stage line keeps the link of the run that ran it: after a relaunch, the stages that ran in an earlier run still link to that run, and the stages of the new run link to the new one.
- A pending or skipped stage line has no link.
- In a local run the comment is kept in the same way, without links: the stage lines a local run updates have no link, and the stage lines of earlier GitHub Actions runs keep theirs.

### Going back to an earlier stage

- When the change goes back to an earlier stage (triage sends it to `implement` or to `tests`, a test problem to `tests`, a verify failure or failed pull request checks to `implement`, or the owner moves the stage back by hand), the comment starts a new section below the earlier ones. It lists the stages from the stage it went back to, through `merge`, with the same skip rules.
- Each section is headed `Round <r>`, the round of its first stage; a section after the first adds `· back to <stage>`, and the cause when the factory knows it: `after triage`, `after a test problem`, `after verify`, `after the pull request's checks`. For example `Round 2 · back to implement after triage`, or `Round 1 · back to tests after a test problem`.
- The earlier sections stay visible, with the states and links they had. Their stages that had not run when the change went back show as skipped with the reason `not reached`.

## Failure flows

- When the factory cannot post or edit the progress comment (GitHub refuses, the network fails, the comment cannot be read), it logs one line saying so and the run goes on as if the update had succeeded; the next update tries again. A failure to update the comment never stops or fails the run.
- When the progress comment was deleted, the next update posts a new one, which from then on is the issue's progress comment.
- A run that stops before any stage starts (an unknown stage in `state.json`) leaves no stage running in the comment.

## Requirements

- **FR-PROGRESS-001**: When a `factory run` starts on an issue with no progress comment, the factory posts one progress comment, starting with `<!-- agent-factory -->`; the issue body is never changed.
- **FR-PROGRESS-002**: Every later update of the issue's progress, in the same run and in every later run of the issue, edits that comment; an issue never carries two progress comments.
- **FR-PROGRESS-003**: The first section lists `spec`, `usecases`, `testcases`, `techspec`, `split`, `tests`, `implement`, `verify`, `pr`, `review`, `triage`, `merge` in this order; `split` only when the project declares components.
- **FR-PROGRESS-004**: Each stage line shows one of the states pending `⬜`, running `🔄` (stage name in bold, with `attempt <a> · round <r>`), passed `✅`, failed `❌`, stopped waiting for the owner `⏸`, or skipped (stage name struck through, with its skip reason), in the formats defined above.
- **FR-PROGRESS-005**: A stage is shown skipped exactly when the run's own rules skip it, with the reason of the skip-reason table; a skip not yet decidable shows the stage as pending.
- **FR-PROGRESS-006**: An issue labelled `factory:small` in a project without components shows `usecases` and `techspec` struck through with `small change`, and every other stage of the list not struck through unless another rule of the skip-reason table applies.
- **FR-PROGRESS-007**: At most one stage line of the comment is running, and the running stage's attempt and round equal those of its current stage group.
- **FR-PROGRESS-008**: When a run stops or ends, no stage line is running.
- **FR-PROGRESS-009**: When a run stops at a stage, that stage's line becomes failed with the failure reason, or stopped waiting for the owner, as the stop table above says.
- **FR-PROGRESS-010**: A stage failed by its gate shows, under its line, a collapsed block with the last 30 lines of the gate's output.
- **FR-PROGRESS-011**: The stop comment is posted as before for every stop; the progress comment does not replace it, and carries no stop marker (`<!-- factory-stop`).
- **FR-PROGRESS-012**: In GitHub Actions, every stage line that ran links to its stage group (latest attempt) in the `Factory` step's log of the run that ran it; pending and skipped lines have no link.
- **FR-PROGRESS-013**: A stage line keeps the link to the run that ran it across later runs; a stage run again in a later run links to the later run.
- **FR-PROGRESS-014**: When the change goes back to an earlier stage, a new section starts at that stage, headed as defined above; the earlier sections stay with their states and links, and their stages that had not run show skipped with `not reached`.
- **FR-PROGRESS-015**: A local run keeps the progress comment with the same rules, and adds no link to the lines it updates; a `--no-push` run posts and edits no progress comment.
- **FR-PROGRESS-016**: A failure to post or edit the progress comment is logged on one line and never stops or fails the run.
- **FR-PROGRESS-017**: Posting or editing the progress comment never starts a factory run.
- **FR-PROGRESS-018**: When the change is merged, every stage line that ran is passed.
- **FR-PROGRESS-019**: The workflow reference (`core/docs/WORKFLOW.md`) describes the progress comment, its states and links, and that it is edited, never repeated; `docs/OPERATING.md` describes how the owner follows a change and finds a failure from the issue; `CHANGELOG.md` has an entry for the change.

## Acceptance criteria

- An issue labelled `factory:small`, in a project without components and with a system to verify, when its run starts → one progress comment: `🔄 **spec** attempt 1 · round 1`, then `~~usecases~~ small change`, `⬜ testcases`, `~~techspec~~ small change`, `⬜ tests`, `⬜ implement`, `⬜ verify`, `⬜ pr`, `⬜ review`, `⬜ triage`, `⬜ merge`; no `split` line.
- A run in `implement`, attempt 2, round 1 → `🔄 **implement** attempt 2 · round 1`; every stage before it ✅ (or struck through) and linked to its group in the Actions log.
- The `tests` gate fails on both attempts → `❌ tests gate failed`, a collapsed block with the gate's last 30 lines, no stage running, and the stop comment posted as today.
- A run stopped for a usage limit in `implement` and relaunched the next day → the same comment is edited (no second one); `implement` is running again; the stages that passed in the first run link to the first run, and `implement` and the stages after it link to the new run.
- The triage of round 1 sends the change back to `implement` → a new section `Round 2 · back to implement after triage` lists `implement` to `merge`; the round 1 section stays with its ✅ stages and links, and its `merge` shows `~~merge~~ not reached`.
- A run whose questions stop it at `spec` → `⏸ spec`, no failure reason, no stage running.
- GitHub refuses the edit of the progress comment → one log line says so and the stage goes on.
- A local run → the comment is updated the same way, and the lines it updates have no link.
