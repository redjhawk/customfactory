# Launch without label: technical specification

Functional specification: [functional.md](functional.md). Issue #92 (part of #89). Builds on #91 (AI requests, on the base branch).

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. It launches by dispatch, reads the issues in the factory from stage labels, and no longer reads `FACTORY_LABEL`. See Design, supervisor.
- **Bash scripts (`core/bin/lib.sh`, `factory.sh`, `tickets.sh`, `doctor.sh`)**: affected. `FACTORY_LABEL` is removed, base bugs and split sub-issues get no run label, `factory tickets` and the split comment change their text, the comment-resume guard is added. See Design, shell.
- **Workflow templates (`templates/github/workflows/factory.yml`, `factory-supervisor.yml`)**: affected. No `issues: labeled` trigger; the comment trigger needs a stage label; no `FACTORY_LABEL`.
- **Configuration templates and examples (`templates/config.sh`, `templates/config.example.sh`, `examples/go-react/config.sh`)**: affected, the `FACTORY_LABEL` line goes.
- **Prompts and skills**: `skills/factory-request/SKILL.md` affected (it tells the owner to add the factory label). `core/prompts/`: not affected after a check (no match for the label; a test greps them).
- **Installer (`install.sh`)**: not affected; it copies the templates. A project's installed workflows that were edited locally get the new version as `*.factory-new` as today.
- **Persistence, migrations, API contract, components**: not affected. State is labels, comments and runs on GitHub, read at each pass. One component, no `contract.md`. Nothing is hard to undo; an existing `ai-dev` label stays on its issues and is ignored (relabelling is the migration use case of #89, out of scope).
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GITHUB.md`, `docs/CONFIGURATION.md`, `docs/GLOSSARY.md`, `docs/RELEASING.md`, `README.md`, `templates/agents-block.md`, `CHANGELOG.md`, `core/VERSION` (minor release, with one line telling the owner to give `FACTORY_TOKEN` the Actions write permission).

## Design

### Supervisor (`core/bin/supervisor.mjs`)

- `LABEL` is removed, and with it `FACTORY_LABEL` from `EXCLUDED_LABELS` (FR-LAUNCH-011, 012). `launchCandidates` is otherwise unchanged: it already skips issues with a `factory:*` label; an issue with `ai-dev` is a candidate like any other.
- `isStageLabel(name, rules)`: `name` starts with `factory:`, is not `FACTORY_SMALL_LABEL` (default `factory:small`) and not `FACTORY_TICKETS_LABEL` (default `factory:tickets`). The supervisor reads those two env names like `lib.sh` does. `launchCandidates` keeps skipping every `factory:*` label (the owner's two included): unchanged.
- `inFactoryIssues(open)`: exported, pure: open issues that have a stage label and no `factory-hold` (FR-LAUNCH-005). `main()` takes its list from `openIssues(repo)` (which already lists open issues with labels, up to 200) instead of `gh issue list --label ai-dev`. Both the resumption loop and the `inFactory` argument of `planQueue` (the issues "in development" of FR-QUEUEPRIO) use it.
- `decide`: the `labeledAt` snapshot field, the function `labeledAt(repo, …)` and the events API read are removed. In `decide`, `owner.at >= labeledAt` is dropped, and in the "no run and no stop" branch `since` is `started?.at`; with no launch or relaunch comment the result is `none('no run, and nobody trusted started one')`. All other rules are unchanged (FR-LAUNCH-006, 007).
- `launchIssue(repo, l)`: posts `launchComment(l)`, then `gh workflow run <WORKFLOW> -R <repo> --ref <FACTORY_BASE_BRANCH or main> -f issue=<n>`. `ensureLabel` is removed; no `--add-label` call remains in the launch path (FR-LAUNCH-003). The comment is posted first, as today, so that the owner sees why. If the dispatch throws, the error is caught: the summary gets the line `#N\tlaunch failed\t<first line of gh's error>` and the text `launch of #N failed`, the pass ends normally and the other launches of the pass still run (FR-LAUNCH-014). The comment stays on the issue; a launch comment with no run behind it makes `decide` treat the issue as started only when it is in the factory, which it is not, so the issue stays a candidate.
- Not launched again while its run is waiting or running (FR-LAUNCH-014): `recentlyLaunched(candidates, byIssue, now, graceMinutes)`, exported and pure, removes from the candidates every issue that has a factory run not completed, or whose latest run was created less than `DEFAULTS.graceMinutes` before `now`. It runs in `main()` on `listed.candidates` before the free places are counted, and every issue it removes holds a place in development: `free` is `FACTORY_MAX_ACTIVE` minus the busy decisions minus those issues, so a launched issue whose run has not set a stage label yet keeps the limit of FR-QUEUEPRIO (the queue line counts it too). The removed issues are listed, on every pass, in the `not launched` lines with the reason `its run started less than N minutes ago` or `a run is queued or in progress`. A dispatched run that GitHub has not listed yet is not seen; the pass takes at most one launch per free place and the next pass is minutes later, so the risk is a rare double dispatch, which the workflow's `concurrency` group queues rather than runs twice at once. This follows the cost of a relaunch comment that today has the same gap.
- `relaunchIssue` is unchanged: its marker-less comment is still what restarts the workflow through `issue_comment`, now on an issue that has a stage label.
- `--dry-run` performs no dispatch, as it performs no label write today.
- Header comments of `supervisor.mjs` are rewritten (no `FACTORY_LABEL`).

### Workflows (`templates/github/workflows/`)

`factory.yml`:

- `on:` is `issue_comment: created` and `workflow_dispatch` with the required `issue` input; the `issues: labeled` trigger is removed (FR-LAUNCH-001, 002).
- Job `if`: `github.actor == github.repository_owner && (github.event_name == 'workflow_dispatch' || (github.event_name == 'issue_comment' && !github.event.issue.pull_request && contains(join(github.event.issue.labels.*.name, ','), 'factory:') && !contains(github.event.issue.labels.*.name, 'factory-hold') && !contains(github.event.comment.body, '<!-- agent-factory -->')))`. The `contains(…, 'factory:')` is a coarse filter: an expression cannot tell `factory:small` from a stage label. A run is skipped, and so never joins the concurrency group, for every issue without any `factory:` label; the exact test is the guard below.
- The `Factory` step gets `FACTORY_EVENT: ${{ github.event_name }}`; the `FACTORY_LABEL` comment line is removed.
- A non-numeric dispatch input makes `factory run` fail with `issue must be a number` (it validates `$1`, see below).

`factory-supervisor.yml`: the `FACTORY_LABEL` env line goes; the comment on the token says that the owner's token posts comments and dispatches the factory workflow (FACTORY_TOKEN needs `actions: write`; manual follow-up below).

### Shell

- `core/bin/lib.sh`: the `FACTORY_LABEL=${FACTORY_LABEL:-ai-dev}` default goes. New `in_factory <issue>`: `gh issue view <n> --json state,labels`; returns 0 when `OPEN`, a label that starts with `factory:` and is neither the small nor the tickets label, and no `factory-hold`. A failed read returns 1.
- `core/bin/factory.sh`:
  - `run` begins with a guard: when `FACTORY_EVENT=issue_comment` and `! in_factory "$ISSUE"`, it logs `#N is not in the factory: the comment starts no run` and exits 0 (FR-LAUNCH-006). A dispatch or a local run never takes this branch (FR-LAUNCH-002), so `factory run 42` on an issue with no stage label starts and sets `factory:spec` as today.
  - The PR titles at the former `$FACTORY_LABEL #$ISSUE` sites (lines about the split PR and the PR title) use the literal `ai-dev #$ISSUE` (FR-LAUNCH-013). A shared constant `PR_TITLE_PREFIX="ai-dev"` is not added: the literal is the branch's prefix as well.
  - `stage_split`: the `gh issue edit … --add-label "$FACTORY_LABEL"` line is removed; the sub-issues keep `type:technical`. The split comment's last paragraph says that the sub-issues are launched by the supervisor's queue, or one by one by dispatch of the factory workflow or `factory run <n>` (FR-LAUNCH-009).
  - `wait_for_base_fix`: the `gh issue edit "$bug" --add-label "$FACTORY_LABEL"` line is removed; the base bug has `base-bug` and `type:technical` and is the work of its AI request (FR-LAUNCH-008). The waiting stop is unchanged.
- `core/bin/tickets.sh`: the closing comment says "Launched by the supervisor's queue, or one by one by dispatching the factory workflow with the issue number or `factory run <n>`." and no longer takes `$FACTORY_LABEL` (FR-LAUNCH-010).
- `core/bin/doctor.sh`: the check at lines 105-106 (factory label exists) is removed (FR-LAUNCH-012).

### Documentation and skills

`core/docs/WORKFLOW.md` (the launch section, the queue rules at "never been in the factory", the defaults line), `docs/OPERATING.md`, `docs/GITHUB.md` (variable table, label list, the first-run steps), `docs/CONFIGURATION.md`, `docs/GLOSSARY.md`, `docs/RELEASING.md`, `README.md`, `templates/agents-block.md`: launching by the supervisor's queue, by dispatch or `factory run <n>`; resuming by an owner comment on an issue in the factory; no factory label, no `FACTORY_LABEL`. `skills/factory-request/SKILL.md`: the sentence about the factory label becomes "the supervisor's queue launches the use cases when it is enabled (it never launches a `type:request`); to start one by hand, dispatch the factory workflow with its number or run `factory run <n>`". The branch `ai-dev/issue-<n>` and the PR title `ai-dev #<n>:` stay as they are. `CHANGELOG.md` gets a `1.0.0` entry and `core/VERSION` becomes `1.0.0`: a major step, since a project's old label trigger and `FACTORY_LABEL` stop working without action.

### Compatibility

A project with `FACTORY_LABEL` in its config or repository variables: nothing reads it. A project that keeps its old installed `factory.yml` keeps the label trigger until it updates; once updated, the label starts nothing. Issues in flight with `ai-dev` and a stage label keep working (the stage label counts). Issues with `ai-dev` and no stage label become candidates of the queue.

### Errors and concurrency

Dispatch failure: see supervisor above. Passes of the supervisor are serialised by its concurrency group. Runs of one issue are serialised by the factory's group; a duplicate dispatch waits.

## Refactoring

None.

## Manual follow-ups (outside the paths the code stages may edit)

- This repository's own installation: `.github/workflows/factory.yml`, `.github/workflows/factory-supervisor.yml`, `.factory/config.sh`, `.factory/config.example.sh`, `.factory/core/**` (a copy of `core/`), `.agents/skills/factory-request/SKILL.md` and `.claude/skills/factory-request/SKILL.md` get the same changes (by `install.sh` update); `AGENTS.md`'s factory block follows `templates/agents-block.md`.
- The owner's `FACTORY_TOKEN` needs the Actions write permission (fine-grained token: Actions, read and write) for the supervisor's dispatch.
- The repository variable `FACTORY_LABEL`, if set, can be deleted.

## Files to change

`core/bin/supervisor.mjs`, `core/bin/lib.sh`, `core/bin/factory.sh`, `core/bin/tickets.sh`, `core/bin/doctor.sh`, `templates/github/workflows/factory.yml`, `templates/github/workflows/factory-supervisor.yml`, `templates/config.sh`, `templates/config.example.sh`, `examples/go-react/config.sh`, `templates/agents-block.md`, `skills/factory-request/SKILL.md`, `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GITHUB.md`, `docs/CONFIGURATION.md`, `docs/GLOSSARY.md`, `docs/RELEASING.md`, `README.md`, `CHANGELOG.md`.

Existing tests that mention `ai-dev` or `FACTORY_LABEL` (`tests/gates.test.sh`, `tests/ai-requests.test.sh`, `tests/supervisor-priority.test.sh`, `tests/supervisor.test.mjs`, `tests/e2e.test.sh`, `tests/checks.test.sh`, `tests/components.test.sh`, `tests/log-groups.test.sh`, `tests/progress-comment.test.sh`, `tests/run-summary.test.sh`) are updated by the tests stage where they assert the old behaviour (label launch, `FACTORY_LABEL` default, `ai-dev` on a base bug).

## Test files per test case

| TC | Test file |
|---|---|
| TC-001, TC-004, TC-021, TC-023, TC-024, TC-025 | `tests/launch-without-label.test.sh` (new: parses the template workflows, greps the tree and the documents) |
| TC-003, TC-010, TC-011, TC-020, TC-022 | `tests/launch-without-label.test.sh` (fake `gh`, `factory run`, `factory doctor`, `FACTORY_EVENT`) |
| TC-009, TC-012, TC-013, TC-019 | `tests/supervisor.test.mjs` (`inFactoryIssues`, `decide`, `launchCandidates`) |
| TC-002, TC-005, TC-006, TC-007, TC-008, TC-015, TC-017 | `tests/supervisor-priority.test.sh` (a whole pass with a fake `gh`, recorded calls; `recentlyLaunched` also in `tests/supervisor.test.mjs`) |
| TC-014, TC-016 | `tests/ai-requests.test.sh` (base bug and split code with a fake `gh`) |
| TC-018 | `tests/tickets.test.sh` |

## Technical requirements

- **TS-LAUNCH-001** (FR-LAUNCH-001, 002, 006): `factory.yml` has no label trigger; the comment trigger needs a `factory:` label and no hold; `factory run` guards comment events with `in_factory`; dispatch and local runs are unguarded.
- **TS-LAUNCH-002** (FR-LAUNCH-003, 004, 014): `launchIssue` comments then dispatches, with no label call; dispatch failure is reported and swallowed; `recentlyLaunched` keeps a launched issue out of the candidates. No supervisor means no dispatch.
- **TS-LAUNCH-003** (FR-LAUNCH-005, 007, 011): `inFactoryIssues` and `isStageLabel` are the only definition of "in the factory"; `decide` drops `labeledAt`; `ai-dev` is in no list.
- **TS-LAUNCH-004** (FR-LAUNCH-008, 009, 010): no run label on base bugs, split sub-issues and use cases of `factory tickets`; texts updated.
- **TS-LAUNCH-005** (FR-LAUNCH-012, 013): `FACTORY_LABEL` removed from code, templates, examples and the doctor; PR titles use the literal `ai-dev`.
- **TS-LAUNCH-006** (FR-LAUNCH-015): documentation, skill and changelog changes listed above.
