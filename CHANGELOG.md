# Changelog

## 1.10.0 — 2026-12-31

### Changes

- The changelog guard of the offline tests no longer reports a Node test that reads its own fixture `CHANGELOG.md` from a temporary directory: a directory from `mkdtempSync` or `mkdtemp` wrapped in another call (`realpathSync(mkdtempSync(...))`), assigned on a separate line from its declaration, or a path under `os.tmpdir()`. A read of the repository's changelog is still refused.
- The changelog guard's tests now cover an `mkdtempSync` import, or an unused temporary directory, before a read of the repository's `CHANGELOG.md`: neither exempts the read, so a later widening of the temporary-directory detection cannot bring back that false negative unnoticed.
- An issue that waits for another issue, or for a base bug, no longer takes a place in development, so it cannot stop the queue. It resumes when that issue closes and a place is free, before new work; with `FACTORY_MAX_ACTIVE=0` it still resumes.
- The supervisor launches first the issue that stopped issues wait for, following chains and the sub-issues of a split issue, also when it belongs to a request that is not in focus.

## 1.9.0 — 2026-12-30

### Changes

- The developer builds every requirement of the change: it updates the technical specification only for how something is built, never to remove or weaken a requirement. A requirement that contradicts a project rule (`AGENTS.md`, a project skill, a decision record) is reported in `blocked.md` as `Category: conflict`, quoting the requirement and the rule; the run stops for the owner as `conflict` (`factory:needs-input`) with the specifications as they were.
- The implement gate fails when a requirement line (`FR-…`, `TS-…`) of the change was deleted or emptied, naming each one; the developer's next attempt gets that output.
- The changelog guard of the offline tests now also refuses a Node check that reads `CHANGELOG.md` into a variable and takes its topmost section by position on a later line (`const text = readFileSync(...CHANGELOG.md...)`, then `text.split(/^## /m)[1]`); such a check reads the section of its own version instead.
- After an update, the supervisor tries once more the issues it had given up on, or that stopped with a merge conflict, with the new version. Each issue gets one try per newer installed version, at the stage where it stopped, with a comment naming both versions; the tries take the free places before new issues. Stops that wait for the owner (questions, one-way doors, sensitive files, runs cancelled by hand) are not tried. Stops recorded before this version carry no version and still wait for the owner.
- A changelog fragment, and a release entry, can now have a `### Optional notes` section, for what a project may do or should know, beside `### Upgrade notes`, for what it must do. Optional notes no longer hold an automatic update (`FACTORY_UPDATES=auto`): only upgrade notes do. The update pull request and its notice show both kinds under their own heading, and the release check refuses an empty notes section or an unknown heading, naming the file.

## 1.8.0 — 2026-12-29

### Changes

- Repairs in a monorepo can edit and test the issue's component; a repair that touches a one-way path or content waits for the owner instead of merging.

## 1.7.0 — 2026-12-28

### Upgrade notes

- `FACTORY_LOG_ATTEMPTS` and `FACTORY_LOG_PAUSE` are now checked: an invalid value, including 0 or a negative number
  of attempts, falls back to its default (4 attempts, a first pause of 10 seconds). 1 or 2 attempts stay allowed, for
  a project that wants fewer retries. The pauses for one check never pass five minutes: the last pause is shortened to
  what is left, one attempt follows it, then no further attempt.

### Changes

- The factory reads the log of a failed check again when it holds colours: recent versions of `gh` refuse to print such a log unless asked to, and the run stopped for the owner instead of going back to implementation.
- The supervisor's queue launches issues labelled `factory:small`. It took the label for a stage label and passed over them without a word in its log.
- An issue the supervisor gives up on keeps its `factory:small` label.
- The factory-update workflow closes the outdated update pull requests and their notices when it opens a newer release's, unless they hold your changes.
- The queue no longer stands still while the request in focus only waits for the owner: the supervisor launches the next request's work, and the first request takes the focus back once it has work again.
- The supervisor's summary says why the focus moved: `request #118 waits for the owner (#196, #193, #134); next: request #122`. An issue whose state the supervisor cannot read no longer ends the pass: it keeps its place and its request's focus.
- An environment stop whose cause also fails on the base branch opens a base bug instead of going to repair, so every issue of that component waits for one fix. A `blocked.md` with `Category: environment` (not about a download) now runs the base check, the suite on the base branch in a separate worktree: in a monorepo the suite of the change's component, or every component's when none is bound yet. Failing there, the issue stops `factory:waiting` for the open base bug or a new one, with no repair; passing, or when the check cannot run, it stops `blocked-env` for the supervisor's repair, as before. A `base-branch` report in a monorepo before the change is bound to a component now runs every component's suite, instead of failing as if the base branch were red.
- The changelog-checks technical specification now names the `changelog.d/129.md` fragment as that change's changelog work and no longer tells readers to write a `## 1.3.2` section or raise `core/VERSION` by hand.
- A non-integer `FACTORY_LOG_ATTEMPTS` or `FACTORY_LOG_PAUSE` no longer skips the log fetch of a failed check (which
  reported "the log was empty"), and large values no longer make one run wait far beyond five minutes per check.

## 1.6.0 — 2026-12-27

### Upgrade notes

- Optional: `FACTORY_LOG_ATTEMPTS` (default 4) and `FACTORY_LOG_PAUSE` (default 10 seconds, doubled after each attempt) tune the retries of a failed check's log fetch.
- Update `.github/workflows/factory-supervisor.yml` from the template: its checkout now uses `fetch-depth: 0`, so the supervisor can tell which release tag contains a request's work. Until then, finished requests stay open and the summary shows `#<n> not checked`.
- The first supervisor pass after the upgrade closes every request that is already finished and released, with one comment each. Reopen a request to keep it open.

### Changes

- At the merge stage, the log of a failed check that GitHub does not serve (a failed fetch, or an empty log) is fetched again a few times with a growing pause; a later success is handled like any readable check (a usage-limited check waits and is re-run, a real failure goes back to implementation).
- When every attempt fails, the stop comment gives, besides the check's link, the error of the last fetch (for example `HTTP 403: Resource not accessible by personal access token`) or says that the log was empty, and the run's log has one line per failed attempt with its error. docs/OPERATING.md says how to read the common errors.
- The supervisor closes a request once all its work is merged and published in a release, with a `Released in vX.Y.Z` comment and the milestone of that version.
- The factory's changelog checks no longer fail when the text they look for sits near the top of a long changelog, so the whole test suite passes again on `main` and the release can be published.
- The supervisor no longer takes an issue whose run is working for one cancelled by hand when a newer run of it was cancelled while waiting, so it never launches more issues than FACTORY_MAX_ACTIVE.

## 1.5.0 — 2026-12-25

### Changes

- A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`.
- At the merge stage, a branch that is behind the base branch is merged with it and pushed; the whole suite runs again, the checks of the updated head are read, and one more review round runs when the merge agent resolved files (it counts towards `FACTORY_MAX_ROUNDS`). A suite failure goes back to `implement`.
- After a resolved conflict, a comment on the issue and the pull request lists the conflicting files, the base commits that caused them and how each was resolved, and flags each block where the base's side was kept.
- A third conflict on the same change, a locked test changed by a side, a sensitive file or markers left stop the run with `merge-conflict`, which the supervisor never relaunches. `merge-failed` now means a refused merge of an up-to-date branch (branch protection).
- Changelog checks in the factory's own tests read the section of their own version, so adding a release section never breaks the check of an earlier change; the offline tests (`tests/changelog-guard.sh`, run by `tests/run.sh`) refuse a test that reads the topmost section of `CHANGELOG.md` by position, naming its file and line.
- `factory update --ref` and the factory-update workflow accept only a release tag `vX.Y.Z` (or nothing for the latest release); the workflow passes its input and variables as data and runs by hand only for the repository owner.
- A conflict in a locked test file where the change and the base branch only added lines is resolved by keeping both sides, instead of stopping the run. After the TDD red commit, the merge of the base branch keeps the change's lines first, then the base's, in each conflicted block of a locked test file or a `FACTORY_LOCKED_EXTRA` file, recomputes `tests.lock` and goes on; the run's log and the progress comment name the files merged this way. When a side removed or changed a line of the common version, or the file was deleted, added on both sides, renamed or is binary, the run still stops with `merge-conflict`, and the stop comment names the file and says that a side changed existing test lines.
- After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two.

## 1.4.0 — 2026-12-24

### Changes

- The supervisor retries a factory run cut by its job's time limit like a crash, instead of leaving the queue stuck; a run cancelled by hand says so in the summary.

## 1.3.4 — 2026-12-23

### Changes

- Every offline test of the factory runs on its own fresh fake issue (`fresh_issue` in `tests/fresh-issue.sh`, unique across a suite run), so a test no longer fails because another one ran before it on the same issue; hand-picked issue numbers fail the offline tests (`tests/hand-picked-issues.sh` names the file and line) (#128, part of #127). Tests and documentation only.

## 1.3.3 — 2026-12-22

### Changes

- The functional specification of request preparation records the closing-confirmation rule of `/factory-request` (the shared understanding is confirmed with a ❓ question and its ➡️, and a message that asks nothing carries no ➡️) and no longer says #154 changed no skill text, so a later change does not revert that paragraph as scope creep. Documentation and tests only.

## 1.3.2 — 2026-12-22

### Changes

- The factory's own tests no longer hold a byte-for-byte copy of the `skill-testing-rules-kill-mutants` evaluation scenario: they check only that the scenario still builds (`evals/run.sh --setup-only`), so a later change may edit the scenario without editing an unrelated, locked test file. Tests only.

## 1.3.1 — 2026-12-21

### Changes

- The technical specification of request preparation names the `skill-request-interview` evaluation (with `tests/interview.test.sh` and `tests/static.test.sh`) as the guard of the one-question-per-message rule (TC-006, FR-REQPREP-004), instead of `skill-request-writes-issues`, which never sees an interview message. Documentation and tests only.

## 1.3.0 — 2026-12-21

### Changes

- `/factory-request` asks its closing confirmation of the shared understanding as a ❓ question with its ➡️ recommendation, like every other question, and never shows a ➡️ recommendation in a message that asks nothing.
- A new evaluation, `skill-request-interview`, plays a whole `/factory-request` session turn by turn, the owner answering `yes`, and fails when a turn asks more than one question, a question comes without its recommendation, a recommendation comes without its question, or the priority question is missing. `evals/README.md` describes multi-turn scenarios.

## 1.2.10 — 2026-12-21

### Changes

- The functional specification of the priority migration no longer contradicts itself on where labels are removed: the label definitions of `ai-dev`, `priority:high` and `priority:low` stay in the repository, the priority labels are removed only from issues, and `ai-dev` from issues and pull requests (FR-PRIOMIG-024). Documentation and tests only; the migration behaves as in 1.2.9.

## 1.2.9 — 2026-12-21

### Changes

- The technical specification of the priority migration traces the recognition of an earlier AI request (TS-PRIOMIG-011) to its own requirement, FR-PRIOMIG-021, instead of the unrelated `UPDATING.md` requirement FR-PRIOMIG-019. Documentation only.

## 1.2.8 — 2026-12-20

### Changes

- The notice of the priority migration counts the issues and pull requests that lost `ai-dev` together, as one count: `ai-dev was removed from <n> issues and pull requests.` (`would be removed` in a dry run), or `No issue or pull request carried ai-dev.` It no longer counts pull requests as issues.
- `UPDATING.md` gives the by-hand command that removes `ai-dev` from every pull request (open, closed or merged), next to the one for issues.

## 1.2.7 — 2026-12-19

### Changes

- The priority migration of `factory update` recognises an AI request it opened earlier by the first line of its body, even when naming the work in that body and linking the work as its sub-issue both failed: a rerun (such as the refreshed update pull request) lists it as already holding its work and opens no second AI request.

## 1.2.6 — 2026-12-16

### Changes

- The creation of an AI request is no longer retried without its priority label: the factory creates it once, and leaves `priority:<x>` out only when it read the repository's labels and the label is missing. A timeout or server error after GitHub created the issue no longer opens a second, unprioritised AI request.

## 1.2.5 — 2026-12-15

### Upgrade notes

- The `factory-update` workflow cannot run the ranking agent (it installs neither `claude` nor its token), so an update to 1.2 made there lists every open request without a priority as `no priority`, without a MoSCoW label; this is expected. To have them ranked, run `factory update` locally with `claude` signed in before merging the update pull request. Otherwise label those requests by hand with one MoSCoW label.

### Changes

- `core/docs/UPDATING.md` ("From 1.1 to 1.2") says that the `factory-update` workflow cannot run the ranking agent, that its requests without a priority are then listed `no priority`, and what to do instead: run `factory update` locally with `claude` signed in before merging, or label them by hand. Documentation only.

## 1.2.4 — 2026-12-14

### Changes

- `docs/OPERATING.md` describes the MoSCoW priority of requests for owners: the four labels, set only on requests, that a request with no priority launches nothing, the queue order, the request in focus, `priority:wont`, conflicting labels, `factory-hold` for one use case and the summary reasons. Documentation only.

## 1.2.3 — 2026-12-14

### Changes

- The factory's own test suite no longer requires `core/VERSION` to be exactly 1.2.2: it checks that the version is at least 1.2.2 and that the 1.2.2 entry is still in the changelog, so later releases pass without editing the test. Nothing changes for installed projects.

## 1.2.2 — 2026-12-14

### Changes

- A new base bug is named in its AI request's body and linked as its sub-issue right after it is created, before any other write that could fail and stop the run, so a stopped run never leaves the base bug loose (not ordered first) or its `must` AI request without work. A rerun keeps that link and opens nothing new.

## 1.2.1 — 2026-12-14

### Changes

- When the base bug could not be created after its AI request was opened, the next run reuses that empty `priority:must` AI request (the lowest-numbered one with the factory's `must` marker, no `Work:` line and no sub-issue) instead of opening another: it opens the base bug under it, gives it the base bug's title and names the base bug in its body, and keeps its labels as they are.

## 1.2.0 — 2026-12-14

### Upgrade notes

- The update to 1.2.0 migrates the project's issues on GitHub once, with `gh` authenticated: open requests get a MoSCoW priority (`priority:high` becomes `priority:must`, `priority:low` becomes `priority:could`, the others get the priority the ranking agent proposes), `ai-dev` is removed from every issue, and open `type:technical` and `base-bug` issues outside any request become the work of new AI requests. Read the section **Migration to request priorities** of the update's notice and review the proposed priorities, the AI requests opened and the loose issues it lists. When it did not run, `core/docs/UPDATING.md` ("From 1.1 to 1.2") says how to do it by hand.

### Changes

- `factory update` (and the installer) from a version before 1.2.0 migrates the project to request priorities: a request with one MoSCoW label keeps it; `priority:high` and `priority:low` become `priority:must` and `priority:could`; a request with no priority, or both old labels, gets `must`, `should` or `could` from the ranking agent, with a one-line reason; a request with two MoSCoW labels is listed as conflicting. AI requests, use cases and closed issues keep their labels.
- It removes the `ai-dev` label from every issue and pull request; issues in the factory go on by their `factory:<stage>` label, and no run is stopped or launched.
- It opens an AI request (`type:ai-request`, `priority:must` for a base bug, `priority:could` otherwise) for each open `type:technical` or `base-bug` issue that belongs to no open request, and makes the issue its sub-issue.
- The notice, printed and in the update pull request, lists each request with its priority and reason, each AI request opened, the issues `ai-dev` was removed from, and the loose issues for the owner to turn into requests. `--dry-run` lists the plan and changes nothing. Running it again changes nothing it already migrated; a failure on GitHub is listed and never fails the update.

## 1.1.0 — 2026-12-14

### Upgrade notes

- Run `.factory/core/bin/factory doctor` (or the installer) once with `gh` authenticated to create the priority labels `priority:must`, `priority:should`, `priority:could` and `priority:wont` on the project's repository.
- Requests opened before this version have no priority label: add one by hand. For the duration a request has none, the supervisor's summary, in its log and on its job summary page, lists its use cases as not launched, `no priority`.

### Changes

- `/factory-request` asks the priority of the request as one of its questions (`must`, `should`, `could` or `wont`, with its recommended level and why), shows it in the issues before creating them, and creates the request with that one `priority:<level>` label, creating the label when missing. Its use cases carry no priority label.
- `/factory-request` asks one question per message, with its recommended answer, and waits for the answer before the next question.
- The use case template of `/factory-request` has a **Documentation** section, right before **Depends on**: the user documentation the change updates and what each must say, or `none` with the reason, and the changelog entry. No use case is written without it.
- `/factory-request` no longer speaks of a label to start the factory: the supervisor's queue launches its use cases, or a dispatch or `factory run <n>` by hand.
- The installer and `factory doctor` create the missing priority labels `priority:must`, `priority:should`, `priority:could` and `priority:wont`, and leave existing ones unchanged. When the installer cannot (no `gh`, not authenticated, no GitHub repository, refused), the installation completes with one note saying that `factory doctor` creates them; `factory doctor` warns with the `gh label create` command of a label it cannot create.

## 1.0.0 — 2026-12-14

### Upgrade notes

- No label starts the factory any more. Launch issues with the supervisor's queue, or by hand with a dispatch of the factory workflow (`gh workflow run factory.yml -f issue=<n>`, or Actions → factory → Run workflow) or `factory run <n>` locally. Update `.github/workflows/factory.yml` and `factory-supervisor.yml` (merge any `*.factory-new` by hand): until then the old label trigger stays.
- `FACTORY_TOKEN` needs the Actions permission, read and write (fine-grained token), so that the supervisor can dispatch the factory workflow.
- `FACTORY_LABEL` is removed: delete it from `.factory/config.sh` and the repository variables if you set it; nothing reads it. Existing `ai-dev` labels are ignored: an issue with `ai-dev` and no `factory:<stage>` label is a candidate of the queue like any other.

### Changes

- Factory runs are launched only by the supervisor's queue, which dispatches the factory workflow with the issue number, or by the owner with that dispatch or `factory run <n>`. Adding a label to an issue no longer starts a run; with the supervisor off, issues launch only by dispatch or locally.
- An issue is in the factory while it is open, has a stage label (`factory:<stage>`, not `factory:small` or `factory:tickets`) and no `factory-hold`. The supervisor resumes and counts in development only those issues, and an owner comment resumes only such an issue: a comment on any other issue starts no run. Resuming after a usage limit, an error, a repair, a closed base bug or an owner comment works as before.
- The supervisor does not launch an issue again for the duration of its queued or running run, or within 15 minutes of its latest run (`a run is queued or in progress`, `its run started less than 15 minutes ago`), and such an issue counts towards `FACTORY_MAX_ACTIVE` until its run sets a stage label. A refused dispatch is reported in the supervisor's summary, in its log and on its job summary page (`launch of #N failed`), and the pass goes on; the issue is launched at a later pass.
- `FACTORY_LABEL` is removed from the configuration, the workflows and the documentation, and `factory doctor` no longer checks a factory label. Base bugs, split sub-issues and the use cases of `factory tickets` get no run label; their comments say they are launched by the supervisor's queue, by dispatch or by `factory run <n>`. Pull request titles keep the `ai-dev #<n>:` prefix, and branches `ai-dev/issue-<n>`.
- `factory run` with an issue that is not a number fails with `issue must be a number`.

## 0.16.0 — 2026-12-13

### Changes

- The factory's own work belongs to a request. A base bug, and a review follow-up of an issue that belongs to no open request (a loose issue, or one whose request is closed), are opened as the `type:technical` work of a new **AI request**: an issue labelled `type:ai-request` that the factory opens with one priority label, `priority:must` for a base bug, `priority:should` for a follow-up the triage judges a bug, `priority:could` for an improvement or documentation. The owner may change or remove that label; the factory never changes it again. A follow-up of an issue of an open request stays its sub-issue, and split sub-issues stay under the issue they split, as before.
- The supervisor treats an AI request as a request (priority gate, request in focus, `won't`, conflicting labels). A base bug goes first in the queue, ahead of every request, so the changes stopped on a failing base branch wait for the duration of its fix only, and it never puts its AI request in focus; at the same priority, the owner's requests go before AI requests. The supervisor's summary, in its log and on its job summary page, and `factory supervise --dry-run` show one line per open AI request, `ai-request #131: should, set by the factory` (or `set by the owner`), and the queue line marks `#133 (base bug)` and `#132 (should, ai-request)`.
- The triage judges each follow-up issue as a `bug`, an `improvement` or `documentation` (`kind`), which gives the priority of its AI request. The factory creates the labels `type:ai-request` and `priority:must|should|could` when missing and leaves existing ones as they are.
- Open `base-bug` issues opened before this version are still waited for and reused as before, ordered as loose issues.

## 0.15.1 — 2026-12-13

### Changes

- A stage's duration no longer includes its before hook (`hook_before_<stage>`): the first attempt's row in the run summary and the stage's duration in the progress comment start when the hook returns, so they compare with the retries. The hook's output stays in the attempt's log group. When the before hook fails, the attempt shows no duration (`—` in the run summary, none in the progress comment) instead of the hook's time.

## 0.15.0 — 2026-12-13

### Changes

- Every factory run in GitHub Actions writes a run summary on its summary page when it ends, also when it stops, fails or crashes: the table `Stages of #<issue>` with one row per stage attempt the run executed (Stage, Attempt, Round, Result, Duration, Log). Results: ✅, `❌ gate failed`, `❌ blocked`, `❌ usage limit`, `❌ error`, ⏸. The Log cell links to the run's page, where the `Factory` step holds that attempt's group. A run that ends before any stage writes `No stage ran in this run.` Local runs write no summary; a summary that cannot be written is logged on one line and never changes the run's outcome.
- The progress comment shows each finished stage's duration: `✅ tests (4m)`, `❌ implement (12m) gate failed`, `⏸ spec (3m)`. A duration runs from the start of the stage's agent to the end of its gate, summed over its attempts and across runs; it reads `45s`, `12m` or `1h 05m`. A stage whose duration is unknown (a comment written by an earlier version, a run killed without a trap) shows none.

## 0.14.0 — 2026-12-12

### Changes

- The `factory-testing-rules` skill, which test authors read in every project, has two new rules. **Independent tests**: each test prepares its own data (fixtures, records, files, state) and never depends on what another test left behind or on the order the tests run in. **The entry under test, not the latest**: a test about one entry of a growing record (a changelog, a history, a log) finds it by its version, date, key or title, never by taking the latest, first or topmost entry, so a newer entry never breaks it. `tests.md` has a good and a bad example of each. Installs and `factory update` bring the new skill text.
- Two evaluation scenarios show a test author applying them: `skill-testing-rules-changelog-entry` (tests of one changelog entry still pass once a newer entry is added) and `skill-testing-rules-independent-tests` (each test of a file-backed store passes run alone, from a clean workspace that keeps the author's static fixtures under `tests/`, and in reverse order).
- `evals/run.sh --list` works without Claude Code installed, as `--setup-only` already did: it runs no agent.
- Only the skill and its evaluations change: the stages and the progress comment work as in 0.13.0.

## 0.13.0 — 2026-12-12

### Upgrade notes

- To let the factory re-run cancelled checks and checks stopped by the usage limit, give the `FACTORY_TOKEN` write access to Actions (fine-grained token: *Actions: Read and write*). Without it a re-run is refused and the run stops with `factory:needs-input`, naming the check and GitHub's answer.

### Changes

- The merge stage sends a pull request check back to implementation only when the check really failed, with its log. Checks that could not run are handled apart:
  - a cancelled check is re-run once and waited for; cancelled again, the run asks the owner with the checks' links. A check the factory cannot re-run (no workflow run behind it, or GitHub refuses) stops the run for the owner with its link and the reason;
  - a failed check whose log shows the account's usage limit (the factory's patterns and `FACTORY_LIMIT_PATTERN`) stops the run as `factory:waiting-limit`, with the reset time when the log states one; the supervisor relaunches it after the reset at the merge stage, where it re-runs the failed and cancelled checks. After three such stops in a row on the same code, the run asks the owner instead;
  - a failed check whose log cannot be read (no job link, fetch failure, empty log) stops the run for the owner, with the check's link and the factory's run link, instead of sending an empty log to the developer.
  None of these counts as a return to implementation (`FACTORY_MAX_CHECKS`).

## 0.12.0 — 2026-12-12

### Upgrade notes

- Label each open request (`type:request`) whose use cases the factory should develop with `priority:must`, `priority:should` or `priority:could`. Until then the supervisor launches none of its use cases. The `priority:high` and `priority:low` labels no longer mean anything; you may delete them.

### Changes

- The supervisor's queue follows the MoSCoW priority of requests: one label on the request, `priority:must`, `priority:should`, `priority:could` or `priority:wont`. Use cases go by their request's priority (must > should > could), then the request's sub-issue order, then the ranking agent, which never moves a use case across priorities. Base bugs and loose issues come after them.
- Nothing without a priority is launched: a request with no priority label (`no priority`), with `priority:wont` (`priority won't`, the request stays open), or with two or more priority labels (`conflicting priority labels`) launches none of its use cases. A priority label on any other issue is ignored and noted (`priority only applies to requests`).
- The request in focus is the one with the highest priority, then the lowest number. A request with an issue in the factory keeps the focus until it has none left.
- A use case labelled `factory-hold` is now listed in the summary (`label factory-hold`); the rest of its request goes on.
- The summary and `factory supervise --dry-run` show each candidate's priority (`#120 (must)`) and every exclusion's reason.
- `priority:high` and `priority:low` are removed: the supervisor no longer reads them, and its launch comment no longer quotes them.
- Only the supervisor's choice of what to launch changes: the stages and the progress comment work as in 0.11.2.

## 0.11.2 — 2026-12-11

### Changes

- `docs/MONOREPOS.md` now says that `factory setup`, the workflow's *Prepare* step, runs every component's `project_setup` in the order of `FACTORY_COMPONENTS`, each with its own component's settings, and stops at the first one that fails; that a top-level `project_setup` stays ignored; and that a `.factory/local/gates.sh` loop over the components should be removed, since it would run each setup twice. The factory's offline tests check this wording. Only documentation changes: the scripts, the stages and the progress comment work as in 0.11.1.

## 0.11.1 — 2026-12-11

### Changes

- The factory's own offline tests look for the folder command rules entry in the 0.10.0 section of the changelog, so later entries, such as 0.11.0's on the progress comment, no longer carry an unrelated line about it. Nothing changes for installed projects.

## 0.11.0 — 2026-12-11

### Changes

- Every issue in the factory now has a progress comment: one comment, posted when the first run starts and edited at every stage change (never a second one; the issue body is untouched), that lists the stages the change goes through with their state: ⬜ pending, 🔄 running with its attempt and round, ✅ passed, ❌ failed with a one-line reason (`gate failed`, `blocked`, `usage limit`, `error`), ⏸ waiting for the owner, or struck through when skipped, with the reason (small change, skipped by configuration, no split, no system to verify, no feature path, part of a split change). In GitHub Actions each stage that ran links to its run, whose `Factory` step holds the stage's log group, and keeps that link after a relaunch. A failed gate's last 30 lines are in a collapsed block under its stage; the stop comment is still posted. When the change goes back to an earlier stage, a new round section starts, named with its cause, and the earlier one stays. Local runs keep the comment without links; `--no-push` runs post none. A failure to update the comment is logged on one line and never stops the run. `docs/OPERATING.md` says how to follow a change and find a failure from it.

## 0.10.0 — 2026-12-10

### Changes

- `factory update` fixes folder command rules in `.factory/config.sh`: a Claude Code rule `Bash(<prefix>/:*)`, such as `Bash(bash tests/:*)`, matches no command under the folder, so agents were refused `bash tests/install.test.sh`. The update rewrites each one into the working form `Bash(<prefix>/*)` (in every command list, a component's included), leaves every other byte of the file as it was, and lists each rewrite as `Bash(bash tests/:*) → Bash(bash tests/*)` in its output and the update pull request's description; `--dry-run` lists them without writing. It happens on the update that installs this version. A config without such rules is left alone and nothing is said about it.
- `factory doctor` warns about each folder command rule left in `FACTORY_CODE_COMMANDS` or `FACTORY_VERIFY_COMMANDS` (top level or a component's), naming the setting, the component and the rule to write instead. The warning does not change its exit status.
- The monorepo guide and example show `Bash(bash tools/tests/*)`; `docs/CONFIGURATION.md` says how to grant a folder of scripts.

## 0.9.0 — 2026-12-10

### Changes

- A factory run's log is grouped by stage: in GitHub Actions, the `Factory` step shows one collapsible group per stage attempt, named `<stage> · attempt <a> · round <r>` (`implement · attempt 2 · round 1`), in the order they ran, the current one growing live. A group holds the stage's preparation, hooks, agent output and gate; a failed gate is the last line of its group, and a retried stage has one group per attempt. The start of the run, skipped stages and the line saying why the run stopped stay outside the groups. A local run prints the same names as `=== … ===` header lines. No line the factory printed before is removed.

## 0.8.2 — 2026-12-06

### Changes

- Local runs no longer commit the empty, read-only placeholder files that Claude Code's sandbox leaves in the worktree (`package.json`, lockfiles, `.env*`, `.npmrc`, shell profiles, ...). After each agent, and after the repair agent, the factory removes every untracked, not ignored, 0-byte file without owner write permission, whatever its name, and logs one line per file. These files no longer reach the pull request or stop a merge as a dependency change. A placeholder that cannot be removed is kept out of git through a marked block in the clone's `.git/info/exclude`, which the next agent run removes; the owner's own lines in that file are left alone. Empty writable files, non-empty files and tracked files are committed as before. Placeholders that earlier runs already committed must be removed by hand.

## 0.8.1 — 2026-12-06

### Upgrade notes

- With `FACTORY_COMPONENTS`, a `project_setup` defined in `.factory/local/gates.sh` to prepare every component by hand is no longer needed: `factory setup` now does it. You may remove it.

### Changes

- `factory setup` (the workflow's *Prepare* step) runs every component's `project_setup` in declaration order when `FACTORY_COMPONENTS` is declared, each with its own settings, after a line `==> setup: <name>`. It ran none before, so a component whose suite runs offline had no dependencies on the runner. A failing command in a component's setup stops it, and setup stops with an error naming that component. Flat projects are unchanged.

## 0.8.0 — 2026-12-04

### Upgrade notes

- `factory-update` now checks for a new release every day instead of every Monday.
- New repository variable `FACTORY_UPDATES=auto`: the update pull request is merged by itself once its checks pass, unless files are left to merge by hand or a version in between has upgrade notes. The default (`pr`) keeps the previous behaviour. Read the warning in `core/docs/UPDATING.md` before turning it on.

### Changes

- Automatic factory updates (`FACTORY_UPDATES=auto`), and a daily check for new releases.
- Each new release found opens an issue "Agent factory vX.Y.Z is available" (label `factory-update`) that announces the update and asks for your decision when one is needed; the update's pull request closes it. The supervisor never launches `factory-update` issues.

## 0.7.0 — 2026-12-02

### Changes

- Each agent is sent less: only the tools its profile allows (`--tools`), no MCP server (`--strict-mcp-config`), and a 5-minute prompt cache (`FACTORY_PROMPT_CACHE_TTL`, `1h` to keep the previous one). The repair agent and the supervisor's probe too. On the evaluation fixture a whole run costs 59 % less, with the same results; less on a runner with no MCP server configured.
- Each agent has a default model: Sonnet for `usecases`, `testcases`, `techspec`, `review-standards`, `merge` and `tickets`, whose work a gate or a later agent checks (about half the cost; every one of their evaluation scenarios passed 3/3 on it), Opus for the others. `FACTORY_MODEL_<AGENT>` sets one agent's model; `FACTORY_MODEL` still sets all of them, and `factory doctor` prints them.
- Small changes: an issue labelled `factory:small` (`FACTORY_SMALL_LABEL`) skips the use cases and the technical specification (with components, only the use cases). 16 % less on the evaluation fixture; new scenario `pipeline-small-change`.
- From the second review round on, the reviewers review the changes since the previous round (with its findings and triage) instead of the whole pull request again: 11 % less per round-2 review in a replay of the evaluation fixture, and the findings of round 1 are not reported again. `state.json` records the reviewed commit (`reviewed_head`).
- Each agent's prompt names the commands its Bash runs, one per call, and says it has no Bash when it has none: agents stopped trying commands their profile refuses (a reviewer running the tests, a verifier chaining `curl` calls), each a turn that resends the whole context. On six scenarios of verify, repair, merge and review: refusals 24 → 0, cost −15 %.
- An agent that reaches its turn limit (`FACTORY_MAX_TURNS`) or its new optional budget (`FACTORY_MAX_BUDGET_USD`, `claude --max-budget-usd`) stops the run for the owner (`agent-limit`), instead of failing as an error the supervisor relaunched three times and then repaired, each time running the same session to the same limit.
- `FACTORY_MAX_BUDGET_USD` is also a repository variable (the workflows pass it on). `factory doctor` warns when the labels `factory:small` or `factory:tickets` (with factory-tickets.yml) do not exist.
- New guide [docs/MONOREPOS.md](docs/MONOREPOS.md): several subprojects in one repository, step by step (components, runner toolchains, what a change does, adding or removing a component later, code outside every component, the stops), with a complete example [examples/monorepo/config.sh](examples/monorepo/config.sh) (Rust server, Kotlin app, Bash scripts), checked by the static tests.
- New guide [docs/COSTS.md](docs/COSTS.md): where the tokens of a run go, what the factory does by default, what to turn on in a new project, how to measure a run. README, GITHUB.md (variables, a Labels section) and OPERATING.md (small changes, splitting a request with `factory:tickets`, the `agent-limit` stop) updated.

### Fixes

- The stage labels no longer remove `factory:small` (nor `factory:tickets`) from an issue: a run resumed after a stop read the label again and found it gone, so it wrote the use cases and the technical specification after all.

### Upgrade notes

- Nothing is required. An agent no longer loads MCP servers, and a suite that runs longer than 5 minutes in one agent turn is cheaper with `FACTORY_PROMPT_CACHE_TTL=1h`: "From 0.6 to 0.7" in `core/docs/UPDATING.md`.
- Six agents run on Sonnet unless `FACTORY_MODEL` is set: `FACTORY_MODEL=claude-opus-5-5` keeps every agent on Opus. Edited workflows need their new `FACTORY_MODEL_<AGENT>` lines merged by hand.
- To use small changes, create the label `factory:small` once; a label of that name you already use for something else needs renaming, or set `FACTORY_SMALL_LABEL`.

## 0.6.0 — 2026-12-02

### Features

- `factory tickets <request>` and the workflow factory-tickets.yml (label `factory:tickets`, `FACTORY_TICKETS_LABEL`) split the owner's request into use-case issues, unattended. The agent writes them to a file without any token; the script publishes them with `FACTORY_TOKEN`, so they are authored by the owner and the factory follows their bodies. Without `FACTORY_TOKEN` (or with a token that is not a trusted author's) the run fails, naming the secret, and creates nothing (#53).
- Monorepos: `FACTORY_COMPONENTS` declares components in `config.sh`, each with its own stack, test hint, tools, paths, commands, test pattern, locked files and `project_*` functions (`component_<name>`). A change is bound to the components its technical specification names, with no label on the issue: only that component's suite, permissions, context and live system apply, and a component without `project_start` has no verify stage. A change across components needs a complete contract (`techspec` gate); the new `split` stage merges the specifications and the contract first, then opens one sub-issue per component that run in parallel, with contract tests on each side; a contract gap stops a component (`contract`) instead of being patched on one side. A flat `config.sh` works as before (#52).

### Upgrade notes

- Nothing is required for a repository that keeps using the factory as before: no new token permission, no `state.json` change, and a flat `config.sh` works unchanged. Step by step, including the two new features: "From 0.5 to 0.6" in `core/docs/UPDATING.md`.
- To use factory-tickets.yml (installed by the update with the other workflows): `FACTORY_TOKEN` must be a trusted author's token, and the label `factory:tickets` must be created once.
- Use cases created earlier by a workflow with its own `GITHUB_TOKEN` stay untrusted (author `github-actions`): the factory never launches them. Recreate them with the owner's token. A project with its own tickets workflow can replace it with factory-tickets.yml, or give it `FACTORY_TOKEN`.
- Monorepos: declare `FACTORY_COMPONENTS` only when no change is in flight past `techspec`, and remove `techspec` from `FACTORY_SKIP_STAGES`.

## 0.5.2 — 2026-11-30

### Fixes

- A feature path step the verify stage cannot run (a restart, another configuration, time passing) no longer loops between implement and verify. The verifier reports it as `not-runnable` and the run stops for the owner as `feature-path`, naming the feature path as what has to change; an implement `blocked.md` can say the same with `Category: feature-path`. The spec stage's run context says what the verifier can run, and the spec prompt keeps such behaviour in the automated tests. An `environment` report is treated as a download only when it says so (`download`, `offline`, a package command), no longer for any `curl` or URL (#47).

## 0.5.1 — 2026-11-30

### Fixes

- The merge stage waits for the pull request's checks before it stops for a human merge (sensitive files, one-way door): a failing check goes back to implementation, and a `needs-human` merge stop is only posted for a PR whose checks pass. The one-way message no longer assumes a migration (#44).
- The specification stages (spec, use cases, test cases, tech spec) can wait for another issue: a `blocked.md` with `Category: issue` and `#N` stops the run as `waiting-issue`, which the supervisor resumes once #N is closed, instead of a functional question that never resumes. Their prompts say to report a missing prerequisite issue this way (#45).

## 0.5.0 — 2026-11-29

### Upgrade notes

- The supervisor now launches one request's use cases at a time, in the order of its sub-issue list. Set `FACTORY_QUEUE_BY_REQUEST=off` to keep the previous order.

### Changes

- The supervisor's queue develops one request at a time: it launches no use case of another request while the request in focus still has an issue in the factory, and it launches a request's use cases in the order of its sub-issue list (redjhawk/atalaya: #2 before #1). `FACTORY_QUEUE_BY_REQUEST=off` keeps the previous order.
- README: the factory's base is pricetracker's first factory, generalized and improved with mattpocock/skills and PDSF's ideas.

## 0.4.2 — 2026-11-29

### Fixes

- A follow-up's title no longer ends with a space when the 90-character cut falls after one, so `followups.md` passes a project's trailing-whitespace lint (redjhawk/atalaya#45). The end-to-end test now checks every commit of a run, not only branch heads that are gone once merged.

## 0.4.1 — 2026-11-29

### Changes

- A block that needs a download stops for the owner (`dependency`) instead of going to a repair. `Category: dependency` now covers third-party files to add as published (a library's built files, fonts, binaries), not only packages. An `environment` report about a download (`curl`, `npm pack`, a registry, no network) is treated as a dependency, since agents have no network and a repair could not download it either (redjhawk/atalaya#14: Leaflet's files).

## 0.4.0 — 2026-11-29

### Upgrade notes

- Nothing is required: no token permission, setting or `state.json` change, and changes in flight resume as they are.
- Optional, once after the merge: give the issues that already exist the new title prefixes with `.factory/core/bin/factory migrate titles` (prints the plan), then `--apply` (see "From 0.3 to 0.4" in `core/docs/UPDATING.md`).
- If you edited the tests or implement prompts' local extensions to describe `blocked.md` yourself, check them against the new categories.

### Changes

- `factory migrate titles [--apply] [--all]`: retitles existing issues with where they come from (below). It finds 0.2's review follow-ups through their change folder and makes them sub-issues too. Without `--apply` it only prints the plan; running it again changes nothing.

- The test author can report a block, as the developer could (`blocked.md`): an environment problem, a missing dependency, or `Category: issue`, code of another issue that is not on the base branch yet. Until now the tests stage ignored the report and stopped at its gate, which the supervisor sent to a repair that could not fix it. A `Category: issue` block, from either stage, waits for that issue to be closed (`waiting-issue`) and the supervisor resumes the run then.
- Titles say where an issue comes from: `/factory-request` titles each use case `[#<request>] …`, and the factory titles each technical task `[#<request> › #<use case>] …` (`[#<issue>] …` when the issue it came from has no parent).

## 0.3.1 — 2026-11-29

### Changes

- `README.md` and `docs/GITHUB.md` document the reasoning effort (`FACTORY_EFFORT`, `FACTORY_EFFORT_<AGENT>`) and the `type:` labels with sub-issues: installation steps, costs, first issue.

## 0.3.0 — 2026-11-29

### Upgrade notes

- The update pull request is enough unless you want the agents to keep 0.2's `high` effort (below): no new token permission (labels and sub-issues need *Issues: read and write*, which `FACTORY_TOKEN` already has) and no change to `state.json`. Changes in flight resume as they are.
- The supervisor's queue now leaves out issues labelled `type:request`. If your repository already uses a label of that name for issues the factory should build, rename it before merging the update.
- If you edited `.claude/skills/factory-request/SKILL.md` or `.agents/skills/factory-request/SKILL.md`, its section 5 changed and will likely come as a `*.factory-new` to merge by hand.
- If a local `.factory/local/spec.md` repeats the old decision-record sentence ("Without this record, a competent agent would …"), align it with the new format (`Design consequence:`, `Decision:`, `Reason:`, `Evidence:`). Existing records stay as they are.
- **The agents' default effort is now `medium`** (it was `high`). To keep 0.2's behaviour, set the repository variable `FACTORY_EFFORT=high` (or `FACTORY_EFFORT=high` in `.factory/config.sh`). The workflows now pass `FACTORY_EFFORT` and `FACTORY_EFFORT_<AGENT>`: merge them by hand if you edited `factory.yml` or `factory-repair.yml`.
- Optional: label the issues opened before 0.3.0 (see "From 0.2 to 0.3" in `core/docs/UPDATING.md`).

### Changes

- Issues are told apart by a `type:` label and nested as GitHub sub-issues: `type:request` (the owner's request, a parent the factory never develops), `type:use-case` (its slices, sub-issues of the request) and `type:technical` (review follow-ups, sub-issues of the use case they came from, and `base-bug` fixes). `/factory-request` creates the request and its use cases; the factory labels and links the technical tasks; the supervisor never launches a `type:request`.
- Reasoning effort per agent: `FACTORY_EFFORT` for all of them (default `medium`) and `FACTORY_EFFORT_<AGENT>` to override one (`SPEC`, `USECASES`, `TESTCASES`, `TECHSPEC`, `TESTS`, `IMPLEMENT`, `VERIFY`, `REVIEW_SPEC`, `REVIEW_STANDARDS`, `TRIAGE`, `MERGE`, `REPAIR`), in `config.sh` or as repository variables. A wrong value stops the run before any agent starts; `factory doctor` shows each agent's effort and the run log says it. See `docs/CONFIGURATION.md`.
- Decision records written by the spec stage use a compact `Design consequence:` / `Decision:` / `Reason:` / `Evidence:` format.
- The verify prompt's heading is "Live-system verifier".
- Provenance and similarity audits of the prompts (`docs/LICENSING_AUDIT.md`, `docs/PDSF_SIMILARITY_AUDIT.md`).

## 0.2.1 — 2026-11-29

### Upgrade notes

- The first update from 0.1.0 needs these `FACTORY_TOKEN` permissions on top of 0.1.0's: Actions *read and write*, Commit statuses *read*, Workflows *read and write*. (0.2.0's notes also asked for a Checks permission, which fine-grained tokens do not have: it is not needed.)

### Changes

- `core/docs/UPDATING.md`: the first update from 0.1.0 lists the token permissions, the supervisor loop on private repositories, and `factory doctor`.
- `docs/GITHUB.md`: no Checks permission.

## 0.2.0 — 2026-11-29

The first version tried on a real project (atalaya): its fixes, a security fix, and a way to update.

### Upgrade notes

- **From 0.1.0, run the installer of this release once** (0.1.0 has no `factory update`), from the repository's root, on a branch:
  `curl -fsSL https://raw.githubusercontent.com/redjhawk/customfactory/v0.2.0/install.sh | bash -s -- --ref v0.2.0 --repo https://github.com/redjhawk/customfactory`.
  It keeps your installed workflows up to date and adds `factory-update.yml`; from then on, updates come as pull requests.
- **Security**: the workflows no longer leave `FACTORY_TOKEN` in `.git/config`, where agents could read it. If you edited them, the update merges the change in; check that `persist-credentials: false` and `gh auth setup-git` are there.
- **`FACTORY_TOKEN` needs more permissions** (docs/GITHUB.md): Actions *read and write* (the supervisor dispatches its next run), Commit statuses *read* (the merge now waits for the pull request's checks), and Workflows *read and write* for update pull requests that change a workflow.
- **On a private repository**, set the variable `FACTORY_SUPERVISOR_LOOP=off`: the supervisor's loop costs about 37,000 Actions minutes a month there.
- **Behaviour you will notice**: the supervisor no longer launches an issue blocked by an open one, nor one labelled `ready-for-human`, `needs-info` or `needs-triage`; the merge waits for the pull request's checks (`FACTORY_CHECKS=0` turns it off); agents no longer see user-invoked skills (`FACTORY_SKILL_EXCLUDE` leaves out more).
- Changes in flight resume with 0.2.0.

### Changes

- **Updates** (#8): releases with `SHA256SUMS`; `factory update`; a weekly `factory-update` workflow that opens a pull request and never merges it; three-way merge of managed files a project edited; `core/docs/UPDATING.md`, `docs/RELEASING.md`.
- **Security** (#2): no token in `.git/config`; agents denied reading `/proc`, `/sys` and login files; `docs/SECURITY.md`.
- **Supervisor** (#3, #18): respects issue dependencies (GitHub's and `Blocked by` sections) and triage labels; `FACTORY_QUEUE_LABEL`, `FACTORY_QUEUE_SKIP_LABELS`; creates the factory label before its first launch; issues opened by a bot are never launched.
- **Account limits** (#16): one table of the limit messages of Claude Code, the Anthropic, OpenAI/Codex, Azure OpenAI, Gemini/Vertex, Bedrock, Mistral and DeepSeek APIs, GitHub Copilot and HTTP 429 (`core/limits.tsv`, `FACTORY_LIMIT_PATTERN`); an error result counts as a failure.
- **Stops and routing** (#4, #14): a missing dependency and a declined request stop for the owner; blocking findings about tests go to the test author.
- **The project's CI** (#13): the merge waits for the pull request's checks and sends failures back to implementation; no trailing whitespace in the files the factory writes.
- **Agents' context** (#5, #20): only model-invoked skills are listed; agents know which files are locked tests and where the verified system's log is; the default of `FACTORY_SKILL_EXCLUDE`, whose absence left agents without skills.
- **Engine** (#6, #18): usage limits in the parallel review, merge conflicts in the glossary, systems started in the background (`project_stop`), unknown stages, refused tool calls named in retries, a reviewer that wrote nothing runs again.
- **GitHub setup** (#7): `docs/GITHUB.md` with every token permission; `FACTORY_SUPERVISOR_LOOP`; `factory doctor` checks secrets and variables.
- **Documentation** (#9): operating, configuring, customizing guides; a documentation index.
- **CI and tests** (#1, #10): shellcheck at warning level; GitHub actions v7; evaluations of the ranking prompt, the new outcomes, and the whole pipeline with real agents.

## 0.1.0 — 2026-11-27

First version.

- Factory engine generalised from the pricetracker factory: stages, gates, state, supervisor, repair, workflows; every project-specific command and path in `.factory/config.sh`.
- New stages and gates: `verify` (feature path on the running system), two-axis review in parallel, one-way doors, single writer of the glossary and decision records, follow-up threshold in triage.
- Extension points: `.factory/local/` prompts, gates, hooks, out-of-scope list.
- Non-destructive installer with manifest, `*.factory-new` for edited files, marked blocks, dry run, uninstall.
- Skills: `factory-request`, `factory-decision`, `factory-testing-rules` and `factory-writing-for-agents` (from mattpocock/skills, MIT).
- `factory doctor` health check.
- Offline tests: installer, gates, end-to-end run with stub agents, supervisor, static checks of the text.
- Behavioural evaluations with real agents: 24 scenarios covering every stage prompt and every skill (`evals/`), run on pull requests that change them.
