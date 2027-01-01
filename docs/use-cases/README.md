# Use cases

## Identifiers numbered by their issue

Specification: `docs/specifications/issue-identifiers/functional.md`

- [UC-ISSUEID-273-01](issue-identifiers/UC-ISSUEID-273-01-parallel-changes-to-one-subject-define-no-identifier-twice.md): parallel changes to one subject define no identifier twice (FR-ISSUEID-001, 002, 004)
- [UC-ISSUEID-273-02](issue-identifiers/UC-ISSUEID-273-02-changed-requirement-keeps-its-identifier.md): a changed requirement keeps its identifier (FR-ISSUEID-003)
- [UC-ISSUEID-273-03](issue-identifiers/UC-ISSUEID-273-03-gates-pass-on-a-specification-with-both-forms.md): gates pass on a specification with both forms (FR-ISSUEID-005, 006, 009, 010)
- [UC-ISSUEID-273-04](issue-identifiers/UC-ISSUEID-273-04-requirement-without-a-test-case-is-named-by-its-whole-identifier.md): a requirement without a test case is named by its whole identifier (FR-ISSUEID-007)
- [UC-ISSUEID-273-05](issue-identifiers/UC-ISSUEID-273-05-deleted-issue-numbered-requirement-fails-the-implement-gate.md): a deleted issue-numbered requirement fails the implement gate (FR-ISSUEID-008)
- [UC-ISSUEID-273-06](issue-identifiers/UC-ISSUEID-273-06-evaluations-check-the-identifiers-the-agent-creates.md): evaluations check the identifiers the agent creates (FR-ISSUEID-011)
- [UC-ISSUEID-273-07](issue-identifiers/UC-ISSUEID-273-07-learn-the-identifier-forms-from-the-documentation.md): learn the identifier forms from the documentation (FR-ISSUEID-012 to 014)

## AI requests

Specification: `docs/specifications/ai-requests/functional.md`

- [UC-AIREQ-001](ai-requests/UC-AIREQ-001-follow-up-of-an-open-request-stays-in-it.md): a follow-up or split sub-issue of an open request stays in it (FR-AIREQ-001, 004, 009)
- [UC-AIREQ-002](ai-requests/UC-AIREQ-002-follow-up-of-a-loose-issue-becomes-an-ai-request.md): a follow-up of an issue under no open request becomes an AI request (FR-AIREQ-002, 005 to 009)
- [UC-AIREQ-003](ai-requests/UC-AIREQ-003-base-bug-goes-first.md): a base bug opens as an AI request and goes first (FR-AIREQ-003, 005 to 008, 011)
- [UC-AIREQ-004](ai-requests/UC-AIREQ-004-owner-changes-the-priority-of-an-ai-request.md): the owner changes the priority of an AI request (FR-AIREQ-009, 010, 014)
- [UC-AIREQ-005](ai-requests/UC-AIREQ-005-owner-requests-go-before-ai-requests.md): owner requests go before AI requests of the same priority (FR-AIREQ-010, 012, 013)
- [UC-AIREQ-006](ai-requests/UC-AIREQ-006-preview-ai-requests-with-dry-run.md): see AI requests in the summary and with `--dry-run` (FR-AIREQ-014 to 016)
- [UC-AIREQ-007](ai-requests/UC-AIREQ-007-learn-the-ai-request-rules-from-the-documentation.md): learn the AI request rules from the documentation (FR-AIREQ-017)
- [UC-AIREQ-008](ai-requests/UC-AIREQ-008-rerun-reuses-the-ai-request-of-a-failed-base-bug.md): a rerun reuses the AI request of a base bug whose creation failed (FR-AIREQ-005, 018, 019)
- [UC-AIREQ-009](ai-requests/UC-AIREQ-009-base-bug-is-linked-before-the-run-can-stop.md): a base bug is linked to its AI request before the run can stop (FR-AIREQ-003, 005, 011, 020)
- [UC-AIREQ-010](ai-requests/UC-AIREQ-010-later-release-does-not-break-the-release-check.md): a later release does not break the release check of the base bug link (FR-AIREQ-021)
- [UC-AIREQ-011](ai-requests/UC-AIREQ-011-failed-creation-of-an-ai-request-is-not-retried.md): a failed creation of an AI request is not retried (FR-AIREQ-022, 023)
- [UC-AIREQ-012](ai-requests/UC-AIREQ-012-ai-request-is-opened-without-a-missing-priority-label.md): an AI request is opened without a priority label that does not exist (FR-AIREQ-022, 023)

## Testing rules

Specification: `docs/specifications/testing-rules/functional.md`

- [UC-TESTRULES-001](testing-rules/UC-TESTRULES-001-tests-prepare-their-own-data.md): each test prepares its own data (FR-TESTRULES-001, 003, 004)
- [UC-TESTRULES-002](testing-rules/UC-TESTRULES-002-test-the-entry-not-the-latest.md): test the entry the test is about, not the latest (FR-TESTRULES-002 to 004)
- [UC-TESTRULES-003](testing-rules/UC-TESTRULES-003-evaluation-shows-the-rules-applied.md): the skill's evaluation shows a test author applying the rules (FR-TESTRULES-004 to 007)
- [UC-TESTRULES-004](testing-rules/UC-TESTRULES-004-project-gets-the-updated-skill.md): a project gets the skill with both rules (FR-TESTRULES-008, 009)

## No tests that pin the wording of prose

Specification: `docs/specifications/prose-tests/functional.md`

- [UC-PROSETEST-001](prose-tests/UC-PROSETEST-001-documentation-only-change-gets-no-test.md): a documentation-only change gets no test and reaches review (FR-PROSETEST-005, 006, 011)
- [UC-PROSETEST-002](prose-tests/UC-PROSETEST-002-behaviour-and-documentation-tests-the-behaviour-only.md): a change with behaviour and documentation is tested for its behaviour only (FR-PROSETEST-005, 007, 008)
- [UC-PROSETEST-003](prose-tests/UC-PROSETEST-003-reviewer-reports-a-test-that-pins-the-wording.md): the standards reviewer reports a test that pins the wording of prose (FR-PROSETEST-009)
- [UC-PROSETEST-004](prose-tests/UC-PROSETEST-004-reviewer-leaves-a-test-of-machine-read-text-alone.md): the standards reviewer leaves a test of machine-read text alone (FR-PROSETEST-010)
- [UC-PROSETEST-005](prose-tests/UC-PROSETEST-005-learn-the-rule-from-the-testing-skill.md): learn the rule from the testing skill in any project (FR-PROSETEST-001 to 004)
- [UC-PROSETEST-006](prose-tests/UC-PROSETEST-006-evaluations-check-the-prose-test-rule.md): evaluations check the rule on its examples (FR-PROSETEST-012)

## Changelog checks

Specification: `docs/specifications/changelog-checks/functional.md`

- [UC-CLCHECK-001](changelog-checks/UC-CLCHECK-001-new-release-section-breaks-no-changelog-check.md): a new release section on top breaks no changelog check (FR-CLCHECK-001 to 003, 006 to 008)
- [UC-CLCHECK-002](changelog-checks/UC-CLCHECK-002-check-that-reads-the-topmost-section-is-refused.md): a check that reads the topmost section is refused, naming file and line (FR-CLCHECK-004, 005, 007)
- [UC-CLCHECK-003](changelog-checks/UC-CLCHECK-003-check-passes-wherever-its-text-sits.md): a changelog check passes wherever its text sits, and the suite passes on `main` (FR-CLCHECK-009 to 011)
- [UC-CLCHECK-004](changelog-checks/UC-CLCHECK-004-learn-the-changelog-work-from-the-technical-spec.md): learn the changelog work of the change (the `changelog.d/129.md` fragment) from the technical specification (FR-CLCHECK-008, 012)
- [UC-CLCHECK-005](changelog-checks/UC-CLCHECK-005-node-check-that-reads-the-topmost-section-over-two-statements-is-refused.md): a Node check that reads the topmost section over two statements is refused, naming the later line (FR-CLCHECK-005, 007, 013, 014)
- [UC-CLCHECK-006](changelog-checks/UC-CLCHECK-006-fixture-changelog-in-a-temporary-directory-is-not-refused.md): a fixture changelog built in a temporary directory is not refused, in wrapped, separately assigned and `os.tmpdir()` forms (FR-CLCHECK-006, 015 to 017)
- [UC-CLCHECK-007](changelog-checks/UC-CLCHECK-007-widening-the-temporary-directory-detection-breaks-the-offline-tests.md): widening the temporary-directory detection until it exempts a real repository changelog read breaks the offline tests (FR-CLCHECK-016, 018, 019)

## Test issues

Specification: `docs/specifications/test-issues/functional.md`

- [UC-TESTISSUE-001](test-issues/UC-TESTISSUE-001-test-runs-on-its-own-fake-issue.md): a test runs on its own fake issue (FR-TESTISSUE-001 to 006)
- [UC-TESTISSUE-002](test-issues/UC-TESTISSUE-002-hand-picked-issue-number-fails-the-offline-tests.md): a hand-picked issue number fails the offline tests (FR-TESTISSUE-007 to 009)
- [UC-TESTISSUE-003](test-issues/UC-TESTISSUE-003-learn-how-to-get-a-fresh-issue-from-the-documentation.md): learn how to get a fresh issue from the documentation (FR-TESTISSUE-010, 011)

## Pull request checks

Specification: `docs/specifications/pr-checks/functional.md`

- [UC-CHECKS-001](pr-checks/UC-CHECKS-001-real-check-failure-returns-to-implementation.md): a real check failure returns the change to implementation (FR-CHECKS-010 to 012, 014)
- [UC-CHECKS-002](pr-checks/UC-CHECKS-002-cancelled-check-is-re-run.md): a cancelled check is re-run (FR-CHECKS-001 to 003, 012, 013)
- [UC-CHECKS-003](pr-checks/UC-CHECKS-003-usage-limited-check-waits-for-reset.md): a usage-limited check stops the run until the reset (FR-CHECKS-004 to 007, 012, 013)
- [UC-CHECKS-004](pr-checks/UC-CHECKS-004-failed-check-with-unreadable-log.md): a failed check with an unreadable log stops for the owner (FR-CHECKS-008, 009, 012)
- [UC-CHECKS-005](pr-checks/UC-CHECKS-005-log-fetch-is-retried-and-later-succeeds.md): a failed log fetch is retried and a later attempt gets the log (FR-CHECKS-015 to 017, 021)
- [UC-CHECKS-006](pr-checks/UC-CHECKS-006-stop-comment-shows-the-fetch-error.md): the stop comment shows why a check's log could not be fetched (FR-CHECKS-018 to 021)
- [UC-CHECKS-007](pr-checks/UC-CHECKS-007-learn-how-to-read-a-fetch-error-from-the-documentation.md): learn how to read a log fetch error from the documentation (FR-CHECKS-022, 026)
- [UC-CHECKS-008](pr-checks/UC-CHECKS-008-invalid-log-retry-setting-falls-back-to-its-default.md): an invalid log retry setting falls back to its default (FR-CHECKS-015, 023, 024)
- [UC-CHECKS-009](pr-checks/UC-CHECKS-009-large-log-retry-values-stay-within-five-minutes.md): large log retry values stay within five minutes (FR-CHECKS-016, 025, 027)
- [UC-CHECKS-010](pr-checks/UC-CHECKS-010-project-opts-out-of-log-retries.md): a project opts out of log retries on purpose (FR-CHECKS-015, 028)

## Supervisor queue priority

Specification: `docs/specifications/supervisor-queue-priority/functional.md`

- [UC-QUEUEPRIO-001](supervisor-queue-priority/UC-QUEUEPRIO-001-priority-label-orders-the-queue.md): one priority label on a request orders the queue (FR-QUEUEPRIO-001, 009, 011 to 013, 015, 017)
- [UC-QUEUEPRIO-002](supervisor-queue-priority/UC-QUEUEPRIO-002-request-without-a-launchable-priority.md): a request without a launchable priority launches nothing (FR-QUEUEPRIO-002 to 004, 007, 010, 014)
- [UC-QUEUEPRIO-003](supervisor-queue-priority/UC-QUEUEPRIO-003-priority-label-on-an-issue-that-is-not-a-request.md): a priority label on an issue that is not a request is ignored (FR-QUEUEPRIO-005)
- [UC-QUEUEPRIO-004](supervisor-queue-priority/UC-QUEUEPRIO-004-hold-one-use-case-of-a-request.md): set one use case aside with `factory-hold` (FR-QUEUEPRIO-006, 007, 010)
- [UC-QUEUEPRIO-005](supervisor-queue-priority/UC-QUEUEPRIO-005-request-in-the-factory-keeps-the-focus.md): a request with an issue in the factory keeps the focus (FR-QUEUEPRIO-008, 010, 014)
- [UC-QUEUEPRIO-006](supervisor-queue-priority/UC-QUEUEPRIO-006-preview-the-queue-with-dry-run.md): preview the queue with `factory supervise --dry-run` (FR-QUEUEPRIO-007, 015, 016)
- [UC-QUEUEPRIO-007](supervisor-queue-priority/UC-QUEUEPRIO-007-learn-the-priority-rules-from-the-documentation.md): learn the priority rules from the documentation (FR-QUEUEPRIO-017, 018)
- [UC-QUEUEPRIO-008](supervisor-queue-priority/UC-QUEUEPRIO-008-learn-the-priority-rules-from-the-operating-page.md): learn the priority rules from `docs/OPERATING.md` alone (FR-QUEUEPRIO-018)

## Folder command rules

Specification: `docs/specifications/folder-command-rules/functional.md`

- [UC-FOLDERRULE-001](folder-command-rules/UC-FOLDERRULE-001-update-rewrites-folder-command-rules.md): `factory update` rewrites folder command rules and lists them (FR-FOLDERRULE-001 to 007)
- [UC-FOLDERRULE-002](folder-command-rules/UC-FOLDERRULE-002-preview-rewrite-with-dry-run.md): preview the rewrite with `--dry-run` (FR-FOLDERRULE-008)
- [UC-FOLDERRULE-003](folder-command-rules/UC-FOLDERRULE-003-doctor-warns-about-folder-command-rules.md): `factory doctor` warns about folder command rules (FR-FOLDERRULE-009 to 011)
- [UC-FOLDERRULE-004](folder-command-rules/UC-FOLDERRULE-004-grant-a-folder-of-scripts-from-the-documentation.md): grant a folder of scripts by following the documentation (FR-FOLDERRULE-012 to 015)
- [UC-FOLDERRULE-005](folder-command-rules/UC-FOLDERRULE-005-release-without-repeating-the-folder-rules-entry.md): release a later version without repeating the folder command rules entry (FR-FOLDERRULE-015, 016)

## Sandbox placeholders

Specification: `docs/specifications/sandbox-placeholders/functional.md`

- [UC-PLACEHOLDER-001](sandbox-placeholders/UC-PLACEHOLDER-001-stage-ends-with-sandbox-placeholders.md): stage ends with sandbox placeholders in the worktree (FR-PLACEHOLDER-001 to 004, 008 to 010)
- [UC-PLACEHOLDER-002](sandbox-placeholders/UC-PLACEHOLDER-002-real-files-that-look-like-placeholders.md): real files the agent leaves are committed as before (FR-PLACEHOLDER-005 to 007)

## Run log groups

Specification: `docs/specifications/run-log-groups/functional.md`

- [UC-LOGGROUP-001](run-log-groups/UC-LOGGROUP-001-read-one-stage-in-actions-log.md): read one stage of a run in the Actions log (FR-LOGGROUP-001 to 003, 007, 011)
- [UC-LOGGROUP-002](run-log-groups/UC-LOGGROUP-002-retried-stage-and-later-rounds.md): find a retried stage or a later round (FR-LOGGROUP-004 to 006, 008)
- [UC-LOGGROUP-003](run-log-groups/UC-LOGGROUP-003-lines-between-stages-and-why-a-run-stopped.md): see what was printed between stages and why a run stopped (FR-LOGGROUP-009 to 011)
- [UC-LOGGROUP-004](run-log-groups/UC-LOGGROUP-004-local-run-stage-headers.md): read stage headers in a local run (FR-LOGGROUP-012)

## Progress comment

Specification: `docs/specifications/progress-comment/functional.md`

- [UC-PROGRESS-001](progress-comment/UC-PROGRESS-001-follow-a-change-from-its-issue.md): follow a change from its issue (FR-PROGRESS-001 to 007, 012, 018)
- [UC-PROGRESS-002](progress-comment/UC-PROGRESS-002-find-why-a-run-stopped.md): find why a run stopped from the issue (FR-PROGRESS-008 to 011)
- [UC-PROGRESS-003](progress-comment/UC-PROGRESS-003-relaunched-run-keeps-the-comment-and-links.md): a relaunched run edits the same comment and keeps earlier links (FR-PROGRESS-002, 013)
- [UC-PROGRESS-004](progress-comment/UC-PROGRESS-004-change-goes-back-to-an-earlier-stage.md): the change goes back to an earlier stage (FR-PROGRESS-014)
- [UC-PROGRESS-005](progress-comment/UC-PROGRESS-005-local-run-and-comment-update-failure.md): local runs and a comment that cannot be updated (FR-PROGRESS-015 to 017)

## Run summary

Specification: `docs/specifications/run-summary/functional.md`

- [UC-RUNSUMMARY-001](run-summary/UC-RUNSUMMARY-001-read-the-stage-table-of-a-run.md): read the stage table on the summary page of a run (FR-RUNSUMMARY-001 to 005, 012)
- [UC-RUNSUMMARY-002](run-summary/UC-RUNSUMMARY-002-crash-empty-run-and-summary-failure.md): a crashed run, an empty run, a local run and a summary that cannot be written (FR-RUNSUMMARY-006 to 009, 011)
- [UC-RUNSUMMARY-003](run-summary/UC-RUNSUMMARY-003-see-stage-durations-in-the-progress-comment.md): see the duration of each finished stage in the progress comment (FR-RUNSUMMARY-010, 011)
- [UC-RUNSUMMARY-004](run-summary/UC-RUNSUMMARY-004-slow-before-hook-does-not-inflate-first-attempt-duration.md): a slow before hook does not inflate the duration of a first attempt (FR-RUNSUMMARY-004, 013)

## Launch without the factory label

Specification: `docs/specifications/launch-without-label/functional.md`

- [UC-LAUNCH-001](launch-without-label/UC-LAUNCH-001-adding-a-label-starts-nothing.md): adding a label starts nothing (FR-LAUNCH-001, 011)
- [UC-LAUNCH-002](launch-without-label/UC-LAUNCH-002-owner-launches-one-issue-on-purpose.md): the owner launches one issue by dispatch or locally (FR-LAUNCH-002, 004, 013)
- [UC-LAUNCH-003](launch-without-label/UC-LAUNCH-003-supervisor-launches-from-the-queue.md): the supervisor launches from the queue without a label (FR-LAUNCH-003, 005, 014)
- [UC-LAUNCH-004](launch-without-label/UC-LAUNCH-004-resume-a-stopped-issue.md): a stopped issue resumes as today (FR-LAUNCH-005 to 007)
- [UC-LAUNCH-005](launch-without-label/UC-LAUNCH-005-issues-the-factory-opens-wait-for-the-queue.md): base bugs, split sub-issues and tickets wait for the queue or a dispatch (FR-LAUNCH-008 to 010)
- [UC-LAUNCH-006](launch-without-label/UC-LAUNCH-006-factory-label-setting-is-gone.md): a leftover `FACTORY_LABEL` setting changes nothing (FR-LAUNCH-011 to 013)
- [UC-LAUNCH-007](launch-without-label/UC-LAUNCH-007-learn-how-to-launch-from-the-documentation.md): learn how to launch a run from the documentation (FR-LAUNCH-015)

## Preparing a request

Specification: `docs/specifications/request-preparation/functional.md`

- [UC-REQPREP-001](request-preparation/UC-REQPREP-001-owner-sets-the-priority-of-the-request.md): the owner sets the priority of the request (FR-REQPREP-001 to 003)
- [UC-REQPREP-002](request-preparation/UC-REQPREP-002-one-question-at-a-time.md): the owner answers one question at a time (FR-REQPREP-004)
- [UC-REQPREP-003](request-preparation/UC-REQPREP-003-use-case-says-what-documentation-it-changes.md): every use case says what documentation it changes (FR-REQPREP-005, 006)
- [UC-REQPREP-004](request-preparation/UC-REQPREP-004-launch-the-created-use-cases.md): launch the use cases the skill created (FR-REQPREP-007)
- [UC-REQPREP-005](request-preparation/UC-REQPREP-005-doctor-creates-the-priority-labels.md): `factory doctor` creates the priority labels (FR-REQPREP-008)
- [UC-REQPREP-006](request-preparation/UC-REQPREP-006-installer-creates-the-priority-labels.md): the installer creates the priority labels (FR-REQPREP-009)
- [UC-REQPREP-007](request-preparation/UC-REQPREP-007-tickets-publish-no-priority-on-use-cases.md): `factory tickets` publishes no priority on use cases (FR-REQPREP-010)
- [UC-REQPREP-008](request-preparation/UC-REQPREP-008-evaluation-checks-the-prepared-request.md): the skill's evaluation checks the prepared request (FR-REQPREP-011)
- [UC-REQPREP-009](request-preparation/UC-REQPREP-009-learn-how-a-request-is-prepared-from-the-documentation.md): learn how a request is prepared from the documentation (FR-REQPREP-012)
- [UC-REQPREP-010](request-preparation/UC-REQPREP-010-evaluation-plays-the-interview-turn-by-turn.md): the skill's evaluation plays the interview turn by turn (FR-REQPREP-013 to 015)
- [UC-REQPREP-011](request-preparation/UC-REQPREP-011-offline-tests-check-the-interview-rules-on-recorded-transcripts.md): offline tests check the interview rules on recorded transcripts (FR-REQPREP-016)
- [UC-REQPREP-012](request-preparation/UC-REQPREP-012-learn-how-an-evaluation-plays-several-turns.md): learn from the evaluation guide how a scenario plays several turns (FR-REQPREP-017)
- [UC-REQPREP-013](request-preparation/UC-REQPREP-013-find-what-guards-the-one-question-rule.md): find what guards the one-question rule from the test-case table (FR-REQPREP-018)
- [UC-REQPREP-014](request-preparation/UC-REQPREP-014-owner-confirms-the-shared-understanding.md): the owner confirms the shared understanding as a last ❓ question with its ➡️ (FR-REQPREP-004)

## Priority migration

Specification: `docs/specifications/priority-migration/functional.md`

- [UC-PRIOMIG-001](priority-migration/UC-PRIOMIG-001-requests-get-their-priority-on-update.md): open requests keep or get a priority on update (FR-PRIOMIG-001 to 004, 006, 012)
- [UC-PRIOMIG-002](priority-migration/UC-PRIOMIG-002-ranking-agent-proposes-a-priority.md): the ranking agent proposes a priority for a request without one (FR-PRIOMIG-005, 012, 016)
- [UC-PRIOMIG-003](priority-migration/UC-PRIOMIG-003-ai-dev-label-removed-runs-go-on.md): the `ai-dev` label is removed from issues and pull requests and runs in progress go on (FR-PRIOMIG-007, 011, 012, 022)
- [UC-PRIOMIG-004](priority-migration/UC-PRIOMIG-004-factory-work-outside-a-request-gets-an-ai-request.md): factory work outside a request gets an AI request (FR-PRIOMIG-006, 008 to 010, 012)
- [UC-PRIOMIG-005](priority-migration/UC-PRIOMIG-005-loose-issues-are-listed-for-the-owner.md): loose issues are listed for the owner to turn into requests (FR-PRIOMIG-012, 013)
- [UC-PRIOMIG-006](priority-migration/UC-PRIOMIG-006-preview-the-migration-with-dry-run.md): preview the migration with `--dry-run` (FR-PRIOMIG-014)
- [UC-PRIOMIG-007](priority-migration/UC-PRIOMIG-007-migration-cannot-run-or-a-change-is-refused.md): GitHub cannot be read or a change is refused (FR-PRIOMIG-015, 017, 022)
- [UC-PRIOMIG-008](priority-migration/UC-PRIOMIG-008-later-updates-and-repeated-updates.md): later and repeated updates migrate nothing twice (FR-PRIOMIG-001, 009, 012)
- [UC-PRIOMIG-009](priority-migration/UC-PRIOMIG-009-learn-the-migration-from-the-documentation.md): learn the migration from the documentation (FR-PRIOMIG-018, 023)
- [UC-PRIOMIG-010](priority-migration/UC-PRIOMIG-010-update-workflow-cannot-rank-requests.md): the update workflow cannot rank requests, and the documentation says what to do (FR-PRIOMIG-005, 016, 019, 020)
- [UC-PRIOMIG-011](priority-migration/UC-PRIOMIG-011-earlier-ai-request-is-recognised-without-later-edits.md): an earlier AI request is recognised even when its later edits failed (FR-PRIOMIG-009, 012, 021)

## Run time limit

Specification: `docs/specifications/run-time-limit/functional.md`

- [UC-TIMELIMIT-001](run-time-limit/UC-TIMELIMIT-001-run-cut-by-its-time-limit-is-retried-like-a-crash.md): a run cut by its time limit is retried like a crash (FR-TIMELIMIT-001, 002, 004, 005)
- [UC-TIMELIMIT-002](run-time-limit/UC-TIMELIMIT-002-run-cancelled-by-hand-waits-for-the-owner.md): a run cancelled by hand waits for the owner (FR-TIMELIMIT-003 to 007)
- [UC-TIMELIMIT-003](run-time-limit/UC-TIMELIMIT-003-preview-a-cancelled-run-with-dry-run.md): preview the decision on a cancelled run with `--dry-run` (FR-TIMELIMIT-008)
- [UC-TIMELIMIT-004](run-time-limit/UC-TIMELIMIT-004-learn-the-cancelled-run-rules-from-the-documentation.md): learn the cancelled-run rules from the documentation (FR-TIMELIMIT-009)

## Run in progress

Specification: `docs/specifications/run-in-progress/functional.md`

- [UC-RUNBUSY-001](run-in-progress/UC-RUNBUSY-001-issue-with-a-run-in-progress-is-busy.md): an issue with a run in progress is busy, whatever newer runs were cancelled (FR-RUNBUSY-001, 006)
- [UC-RUNBUSY-002](run-in-progress/UC-RUNBUSY-002-run-cancelled-before-any-step-never-ran.md): a run cancelled before any step counts as never run (FR-RUNBUSY-002, 003, 005, 007)
- [UC-RUNBUSY-003](run-in-progress/UC-RUNBUSY-003-cancelled-runs-after-steps-keep-their-handling.md): a run cancelled after its steps keeps its handling (FR-RUNBUSY-004, 008)
- [UC-RUNBUSY-004](run-in-progress/UC-RUNBUSY-004-learn-the-busy-and-never-run-rules-from-the-documentation.md): learn the busy and never-run rules from the documentation (FR-RUNBUSY-009)

## Closing a request

Specification: `docs/specifications/request-closing/functional.md`

- [UC-REQCLOSE-001](request-closing/UC-REQCLOSE-001-finished-request-closes-in-its-release.md): a finished request closes in the release that contains its work (FR-REQCLOSE-001, 004 to 006, 009, 011)
- [UC-REQCLOSE-002](request-closing/UC-REQCLOSE-002-finished-request-waits-for-a-release.md): a finished request waits for a release (FR-REQCLOSE-005, 008, 011)
- [UC-REQCLOSE-003](request-closing/UC-REQCLOSE-003-finished-request-in-a-repository-without-release.md): a finished request closes in a repository with no release (FR-REQCLOSE-007, 011)
- [UC-REQCLOSE-004](request-closing/UC-REQCLOSE-004-unfinished-request-stays-open.md): a request with open work or no sub-issue stays open (FR-REQCLOSE-001 to 004)
- [UC-REQCLOSE-005](request-closing/UC-REQCLOSE-005-reopened-request-closes-again-for-new-work.md): a reopened request closes again only for new work (FR-REQCLOSE-010, 011)
- [UC-REQCLOSE-006](request-closing/UC-REQCLOSE-006-unreadable-information-or-interrupted-closing.md): unreadable information or an interrupted closing (FR-REQCLOSE-012)
- [UC-REQCLOSE-007](request-closing/UC-REQCLOSE-007-preview-request-closing-with-dry-run.md): preview the closing with `--dry-run` (FR-REQCLOSE-011, 013)
- [UC-REQCLOSE-008](request-closing/UC-REQCLOSE-008-learn-request-closing-from-the-documentation.md): learn how requests close from the documentation (FR-REQCLOSE-014)

## Update ref

Specification: `docs/specifications/update-ref/functional.md`

- [UC-UPDATEREF-001](update-ref/UC-UPDATEREF-001-update-to-the-latest-or-a-chosen-release-from-a-terminal.md): update to the latest or a chosen release from a terminal (FR-UPDATEREF-001, 002)
- [UC-UPDATEREF-002](update-ref/UC-UPDATEREF-002-terminal-rejects-a-ref-that-is-not-a-release-tag.md): the terminal rejects a ref that is not a release tag (FR-UPDATEREF-003)
- [UC-UPDATEREF-003](update-ref/UC-UPDATEREF-003-owner-launches-the-update-workflow-by-hand.md): the owner launches the update workflow by hand; others are skipped (FR-UPDATEREF-002, 004, 005)
- [UC-UPDATEREF-004](update-ref/UC-UPDATEREF-004-repository-variables-reach-the-update-as-data.md): repository variables reach the update as data (FR-UPDATEREF-006, 008)
- [UC-UPDATEREF-005](update-ref/UC-UPDATEREF-005-offline-check-guards-the-workflow-file.md): the offline check guards the workflow file (FR-UPDATEREF-006, 007)
- [UC-UPDATEREF-006](update-ref/UC-UPDATEREF-006-learn-the-ref-and-owner-rules-from-the-documentation.md): learn the ref and owner rules from the documentation (FR-UPDATEREF-009)

## Repair within the issue's component

Specification: `docs/specifications/repair-component/functional.md`

- [UC-REPAIRCOMP-001](repair-component/UC-REPAIRCOMP-001-repair-works-in-the-issue-s-component.md): a repair works in the issue's component (FR-REPAIRCOMP-001 to 003)
- [UC-REPAIRCOMP-002](repair-component/UC-REPAIRCOMP-002-issue-without-a-component-is-repaired-in-shared-paths.md): an issue without a component is repaired in the shared paths only (FR-REPAIRCOMP-004 to 006)
- [UC-REPAIRCOMP-003](repair-component/UC-REPAIRCOMP-003-one-way-fix-waits-for-the-owner.md): a one-way fix is left to the owner (FR-REPAIRCOMP-008 to 010)
- [UC-REPAIRCOMP-004](repair-component/UC-REPAIRCOMP-004-owner-merges-a-one-way-repair-and-the-issue-resumes.md): the owner merges a one-way repair and the issue resumes once (FR-REPAIRCOMP-013 to 016)
- [UC-REPAIRCOMP-005](repair-component/UC-REPAIRCOMP-005-ordinary-fix-is-merged-and-the-issue-relaunched.md): a fix that is not one-way is merged and the issue relaunched (FR-REPAIRCOMP-011, 012)
- [UC-REPAIRCOMP-006](repair-component/UC-REPAIRCOMP-006-owner-closes-a-one-way-repair-without-merging.md): the owner closes a one-way repair without merging (FR-REPAIRCOMP-015)
- [UC-REPAIRCOMP-007](repair-component/UC-REPAIRCOMP-007-flat-configuration-repair-is-unchanged.md): a repair in a flat configuration is unchanged (FR-REPAIRCOMP-007)
- [UC-REPAIRCOMP-008](repair-component/UC-REPAIRCOMP-008-learn-the-repair-rules-from-the-documentation.md): learn the repair rules from the documentation (FR-REPAIRCOMP-017, 018)

## Focus waits for people

Specification: `docs/specifications/focus-waits-for-people/functional.md`

- [UC-FOCUSWAIT-001](focus-waits-for-people/UC-FOCUSWAIT-001-next-request-is-launched-while-the-focus-waits-for-people.md): the next request's work is launched while the request in focus waits for people (FR-FOCUSWAIT-001, 002, 006, 008)
- [UC-FOCUSWAIT-002](focus-waits-for-people/UC-FOCUSWAIT-002-request-with-work-keeps-the-focus.md): a request with work keeps the focus (FR-FOCUSWAIT-002, 003)
- [UC-FOCUSWAIT-003](focus-waits-for-people/UC-FOCUSWAIT-003-answered-request-takes-the-focus-back-by-rank.md): an answered request takes the focus back by its rank (FR-FOCUSWAIT-004, 006)
- [UC-FOCUSWAIT-004](focus-waits-for-people/UC-FOCUSWAIT-004-see-why-the-focus-moved-and-preview-it.md): see why the focus moved, and preview it with `--dry-run` (FR-FOCUSWAIT-005, 007, 008)
- [UC-FOCUSWAIT-005](focus-waits-for-people/UC-FOCUSWAIT-005-learn-the-focus-rules-from-the-documentation.md): learn the focus rules from the documentation (FR-FOCUSWAIT-009)

## The focus moves on when a wait cannot end without the owner

Specification: `docs/specifications/focus-owner-waits/functional.md`

- [UC-OWNERWAIT-001](focus-owner-waits/UC-OWNERWAIT-001-focus-passes-on-when-the-awaited-issue-is-held.md): the focus passes on when the awaited issue is held (FR-OWNERWAIT-001, 005, 006)
- [UC-OWNERWAIT-002](focus-owner-waits/UC-OWNERWAIT-002-focus-passes-on-when-issues-wait-for-each-other.md): the focus passes on when issues wait for each other (FR-OWNERWAIT-002, 005, 007)
- [UC-OWNERWAIT-003](focus-owner-waits/UC-OWNERWAIT-003-wait-that-can-go-on-keeps-the-focus.md): a wait that can go on keeps the focus (FR-OWNERWAIT-003, 004, 009)
- [UC-OWNERWAIT-004](focus-owner-waits/UC-OWNERWAIT-004-owner-removes-the-cause-and-the-wait-goes-on.md): the owner removes the cause and the wait goes on (FR-OWNERWAIT-010)
- [UC-OWNERWAIT-005](focus-owner-waits/UC-OWNERWAIT-005-preview-the-waits-with-dry-run-and-without-the-request-queue.md): preview the waits with `--dry-run`, and see them without the request queue (FR-OWNERWAIT-006, 007, 008, 011)
- [UC-OWNERWAIT-006](focus-owner-waits/UC-OWNERWAIT-006-learn-the-owner-waits-from-the-documentation.md): learn the waits that need the owner from the documentation (FR-OWNERWAIT-012 to 015)

## Merge of the base branch

Specification: `docs/specifications/base-merge/functional.md`

- [UC-BASEMERGE-001](base-merge/UC-BASEMERGE-001-added-tests-on-both-sides-are-kept.md): test cases added on both sides of a locked test file are kept (FR-BASEMERGE-001 to 003, 008 to 010)
- [UC-BASEMERGE-002](base-merge/UC-BASEMERGE-002-changed-test-lines-stop-the-run.md): a side that changed existing test lines stops the run (FR-BASEMERGE-003 to 005)
- [UC-BASEMERGE-003](base-merge/UC-BASEMERGE-003-other-conflicts-of-the-same-merge.md): other conflicts of the same merge are handled as today (FR-BASEMERGE-006, 007)
- [UC-BASEMERGE-004](base-merge/UC-BASEMERGE-004-learn-the-rule-from-the-documentation.md): learn the rule from the documentation (FR-BASEMERGE-011)

## Update of a ready pull request at the merge stage

Specification: `docs/specifications/merge-update/functional.md`

- [UC-MERGEUPDATE-001](merge-update/UC-MERGEUPDATE-001-behind-branch-is-updated-and-merged.md): a ready branch that is only behind is updated and merged (FR-MERGEUPDATE-001, 003, 006 to 009, 011)
- [UC-MERGEUPDATE-002](merge-update/UC-MERGEUPDATE-002-conflict-is-resolved-reviewed-and-merged.md): a conflict of the update is resolved, reviewed once more and merged (FR-MERGEUPDATE-001, 004 to 009, 011, 012, 015)
- [UC-MERGEUPDATE-003](merge-update/UC-MERGEUPDATE-003-refused-merge-because-the-base-moved.md): a merge refused because the base moved is cured by an update (FR-MERGEUPDATE-001, 002, 004, 016)
- [UC-MERGEUPDATE-004](merge-update/UC-MERGEUPDATE-004-suite-or-check-fails-after-the-update.md): the suite or a check fails after the update; the review that follows covers the update, so no second round runs for it (FR-MERGEUPDATE-006 to 008, 009)
- [UC-MERGEUPDATE-005](merge-update/UC-MERGEUPDATE-005-third-conflict-stops-for-the-owner.md): a third conflict stops the run for the owner (FR-MERGEUPDATE-011 to 013, 017)
- [UC-MERGEUPDATE-006](merge-update/UC-MERGEUPDATE-006-conflict-the-factory-may-not-resolve.md): a conflict the factory may not resolve names its kind and file (FR-MERGEUPDATE-004, 011, 014, 017)
- [UC-MERGEUPDATE-007](merge-update/UC-MERGEUPDATE-007-no-review-round-left-after-a-resolution.md): a resolved conflict with no review round left stops for the owner (FR-MERGEUPDATE-009, 010)
- [UC-MERGEUPDATE-008](merge-update/UC-MERGEUPDATE-008-other-merge-failures-stop-as-today.md): branch protection and other merge failures stop as today (FR-MERGEUPDATE-003, 016)
- [UC-MERGEUPDATE-009](merge-update/UC-MERGEUPDATE-009-base-side-kept-is-flagged-for-review.md): a block resolved by keeping the base's side is flagged (FR-MERGEUPDATE-005, 015)
- [UC-MERGEUPDATE-010](merge-update/UC-MERGEUPDATE-010-learn-the-merge-update-from-the-documentation.md): learn the merge update from the documentation (FR-MERGEUPDATE-017, 018)

## Environment base check

Specification: `docs/specifications/environment-base-check/functional.md`

- [UC-ENVBASE-001](environment-base-check/UC-ENVBASE-001-environment-stop-failing-on-base-opens-a-base-bug.md): an environment stop that also fails on the base branch opens a base bug (FR-ENVBASE-001 to 003, 007)
- [UC-ENVBASE-002](environment-base-check/UC-ENVBASE-002-second-issue-waits-for-the-same-base-bug.md): a second issue waits for the same base bug and resumes when it is closed (FR-ENVBASE-004, 010)
- [UC-ENVBASE-003](environment-base-check/UC-ENVBASE-003-environment-stop-passing-on-base-goes-to-repair.md): an environment stop that passes on the base branch goes to repair (FR-ENVBASE-005 to 007)
- [UC-ENVBASE-004](environment-base-check/UC-ENVBASE-004-download-and-other-reports-are-not-checked.md): download reports and other categories behave as before (FR-ENVBASE-008, 009)
- [UC-ENVBASE-005](environment-base-check/UC-ENVBASE-005-learn-the-rule-from-the-documentation.md): learn the environment base check from the documentation (FR-ENVBASE-011, 012)

## Update supersede

Specification: `docs/specifications/update-supersede/functional.md`

- [UC-SUPERSEDE-001](update-supersede/UC-SUPERSEDE-001-newer-update-closes-the-outdated-one.md): a newer release's update closes the outdated update pull requests and their notices (FR-SUPERSEDE-001, 003, 004, 006, 008)
- [UC-SUPERSEDE-002](update-supersede/UC-SUPERSEDE-002-outdated-update-with-owner-commits-stays-open.md): an outdated update that holds the owner's commits stays open and is named in the new notice (FR-SUPERSEDE-002 to 006)
- [UC-SUPERSEDE-003](update-supersede/UC-SUPERSEDE-003-nothing-else-is-closed.md): a run that opens no update, or finds nothing outdated, closes nothing (FR-SUPERSEDE-006, 007, 009)
- [UC-SUPERSEDE-004](update-supersede/UC-SUPERSEDE-004-learn-the-supersede-rules-from-the-documentation.md): learn the supersede rules from the documentation (FR-SUPERSEDE-010)

## Keep every requirement

Specification: `docs/specifications/keep-requirements/functional.md`

- [UC-REQKEEP-001](keep-requirements/UC-REQKEEP-001-developer-builds-every-requirement.md): the developer builds every requirement and updates the technical specification only for how it is built (FR-REQKEEP-001 to 003, 016)
- [UC-REQKEEP-002](keep-requirements/UC-REQKEEP-002-missing-package-stops-as-dependency.md): a requirement that needs a missing package stops as `dependency` (FR-REQKEEP-003, 004)
- [UC-REQKEEP-003](keep-requirements/UC-REQKEEP-003-requirement-against-a-project-rule-stops-as-conflict.md): a requirement that contradicts a project rule stops as `conflict` (FR-REQKEEP-003, 005 to 011)
- [UC-REQKEEP-004](keep-requirements/UC-REQKEEP-004-gate-fails-on-a-deleted-or-emptied-requirement.md): the implement gate fails on a deleted or emptied requirement (FR-REQKEEP-012 to 015)
- [UC-REQKEEP-005](keep-requirements/UC-REQKEEP-005-gate-accepts-legitimate-edits-and-earlier-removals.md): the gate accepts legitimate edits and requirements the owner already removed (FR-REQKEEP-016, 017)
- [UC-REQKEEP-006](keep-requirements/UC-REQKEEP-006-learn-the-conflict-stop-from-the-documentation.md): learn the `conflict` stop and the requirement check from the documentation (FR-REQKEEP-018, 019, 022)
- [UC-REQKEEP-007](keep-requirements/UC-REQKEEP-007-evaluations-check-dependency-and-conflict.md): evaluations check the `dependency` and `conflict` stops (FR-REQKEEP-020, 021)

## Upgrade notes and optional notes

Specification: `docs/specifications/upgrade-notes/functional.md`

- [UC-UPNOTES-001](upgrade-notes/UC-UPNOTES-001-maintainer-writes-optional-notes-in-a-fragment.md): a maintainer writes optional notes in a fragment (FR-UPNOTES-001)
- [UC-UPNOTES-002](upgrade-notes/UC-UPNOTES-002-malformed-notes-section-is-refused.md): a malformed or empty notes section is refused, naming the file (FR-UPNOTES-002 to 004)
- [UC-UPNOTES-003](upgrade-notes/UC-UPNOTES-003-changelog-entry-shows-upgrade-notes-then-optional-notes.md): the changelog entry shows upgrade notes, then optional notes, then changes (FR-UPNOTES-005)
- [UC-UPNOTES-004](upgrade-notes/UC-UPNOTES-004-update-with-only-optional-notes-merges-itself.md): an update with only optional notes merges itself (FR-UPNOTES-006, 008)
- [UC-UPNOTES-005](upgrade-notes/UC-UPNOTES-005-update-with-upgrade-notes-waits-for-the-owner.md): an update with upgrade notes waits for the owner (FR-UPNOTES-006, 007)
- [UC-UPNOTES-006](upgrade-notes/UC-UPNOTES-006-published-upgrade-notes-and-pr-mode-keep-their-meaning.md): published upgrade notes and `pr` mode keep their meaning (FR-UPNOTES-009, 010)
- [UC-UPNOTES-007](upgrade-notes/UC-UPNOTES-007-learn-the-two-kinds-of-notes-from-the-documentation.md): learn the two kinds of notes from the documentation (FR-UPNOTES-011, 012, 014)
- [UC-UPNOTES-008](upgrade-notes/UC-UPNOTES-008-owner-updates-the-local-prompts-by-hand.md): the owner updates the local prompts by hand (FR-UPNOTES-013)

## Update retry

Specification: `docs/specifications/update-retry/functional.md`

- [UC-UPDRETRY-001](update-retry/UC-UPDRETRY-001-given-up-issue-is-tried-again-after-an-update.md): an issue the factory gave up on is tried again after an update (FR-UPDRETRY-001, 002, 008, 013)
- [UC-UPDRETRY-002](update-retry/UC-UPDRETRY-002-one-try-per-installed-version.md): one try per installed version, and only for a newer one (FR-UPDRETRY-003 to 005)
- [UC-UPDRETRY-003](update-retry/UC-UPDRETRY-003-stops-that-wait-for-the-owner-are-not-tried.md): stops that wait for the owner, held and closed issues are not tried (FR-UPDRETRY-006, 007)
- [UC-UPDRETRY-004](update-retry/UC-UPDRETRY-004-tries-take-the-free-places-before-new-issues.md): update retries take the free places before new issues (FR-UPDRETRY-009 to 012)
- [UC-UPDRETRY-005](update-retry/UC-UPDRETRY-005-unknown-version-or-refused-start.md): unknown version, unreadable installed version or refused start (FR-UPDRETRY-014 to 016)
- [UC-UPDRETRY-006](update-retry/UC-UPDRETRY-006-preview-update-retries-with-dry-run.md): preview update retries with `--dry-run` (FR-UPDRETRY-017)
- [UC-UPDRETRY-007](update-retry/UC-UPDRETRY-007-learn-the-update-retry-from-the-documentation.md): learn the update retry from the documentation (FR-UPDRETRY-018 to 021)

## Waiting issue place

Specification: `docs/specifications/waiting-issue-place/functional.md`

- [UC-WAITPLACE-001](waiting-issue-place/UC-WAITPLACE-001-waiting-issue-leaves-its-place-to-the-queue.md): a waiting issue leaves its place to the queue (FR-WAITPLACE-001 to 003, 010, 011)
- [UC-WAITPLACE-002](waiting-issue-place/UC-WAITPLACE-002-ended-wait-resumes-into-a-free-place.md): an issue whose wait has ended resumes into a free place (FR-WAITPLACE-004 to 008)
- [UC-WAITPLACE-003](waiting-issue-place/UC-WAITPLACE-003-max-active-zero-still-resumes-waiting-issues.md): `FACTORY_MAX_ACTIVE=0` still resumes waiting issues (FR-WAITPLACE-009)
- [UC-WAITPLACE-004](waiting-issue-place/UC-WAITPLACE-004-preview-the-waiting-places-with-dry-run.md): preview the waiting places with `--dry-run` (FR-WAITPLACE-002, 007, 012)
- [UC-WAITPLACE-005](waiting-issue-place/UC-WAITPLACE-005-learn-the-waiting-rules-from-the-documentation.md): learn the waiting rules from the documentation (FR-WAITPLACE-013 to 018)

## Awaited issue first

Specification: `docs/specifications/awaited-issue-first/functional.md`

- [UC-AWAITED-001](awaited-issue-first/UC-AWAITED-001-issue-that-stopped-issues-wait-for-is-launched-first.md): the issue that stopped issues wait for is launched first (FR-AWAITED-001, 003, 004, 007, 012)
- [UC-AWAITED-002](awaited-issue-first/UC-AWAITED-002-held-awaited-issue-is-not-launched.md): an awaited issue the owner holds is not launched and names the issues waiting for it (FR-AWAITED-005, 006)
- [UC-AWAITED-003](awaited-issue-first/UC-AWAITED-003-open-dependency-of-an-awaited-issue-is-awaited-too.md): the open dependency of an awaited issue is awaited too (FR-AWAITED-001, 005)
- [UC-AWAITED-004](awaited-issue-first/UC-AWAITED-004-dependency-between-unlaunched-issues-moves-nothing.md): a dependency between unlaunched issues moves nothing ahead (FR-AWAITED-002)
- [UC-AWAITED-005](awaited-issue-first/UC-AWAITED-005-order-of-the-free-places.md): the free places go to awaited issues after base bugs and before the rest (FR-AWAITED-007 to 009)
- [UC-AWAITED-006](awaited-issue-first/UC-AWAITED-006-launched-awaited-issue-does-not-take-the-focus.md): a launched awaited issue does not take the focus (FR-AWAITED-013)
- [UC-AWAITED-007](awaited-issue-first/UC-AWAITED-007-order-holds-without-request-queue-and-stops-at-no-places.md): the order holds without the request queue, and no place means no launch (FR-AWAITED-010, 011)
- [UC-AWAITED-008](awaited-issue-first/UC-AWAITED-008-preview-awaited-issues-with-dry-run.md): preview the awaited issues with `--dry-run` (FR-AWAITED-009, 015)
- [UC-AWAITED-009](awaited-issue-first/UC-AWAITED-009-unreadable-issue-on-the-walk.md): an unreadable issue on the walk makes nothing behind it awaited (FR-AWAITED-014)
- [UC-AWAITED-010](awaited-issue-first/UC-AWAITED-010-learn-the-awaited-issue-rules-from-the-documentation.md): learn the awaited issue rules from the documentation (FR-AWAITED-016 to 019)

## Held issues listed

Specification: `docs/specifications/held-issues-listed/functional.md`

- [UC-HELDLIST-001](held-issues-listed/UC-HELDLIST-001-full-factory-lists-every-issue-not-launched.md): a full factory lists every issue not launched, with its reason (FR-HELDLIST-001, 003, 004, 006 to 009, 012)
- [UC-HELDLIST-002](held-issues-listed/UC-HELDLIST-002-usage-limit-is-the-reason-of-ready-issues.md): the usage limit is the reason of the ready issues (FR-HELDLIST-002, 003, 005 to 009)
- [UC-HELDLIST-003](held-issues-listed/UC-HELDLIST-003-free-place-keeps-the-queue-order.md): with a free place the queue order stays as it is (FR-HELDLIST-010)
- [UC-HELDLIST-004](held-issues-listed/UC-HELDLIST-004-max-active-zero-lists-ready-issues.md): `FACTORY_MAX_ACTIVE=0` lists the ready issues (FR-HELDLIST-001, 004, 011)
- [UC-HELDLIST-005](held-issues-listed/UC-HELDLIST-005-preview-the-held-issues-with-dry-run.md): preview the held issues with `--dry-run` (FR-HELDLIST-012, 013)
- [UC-HELDLIST-006](held-issues-listed/UC-HELDLIST-006-learn-the-held-issue-lines-from-the-documentation.md): learn the held issue lines from the documentation (FR-HELDLIST-014 to 016)

## Setup

- [UC-SETUP-001](setup/UC-SETUP-001-prepare-runner-flat-configuration.md): prepare the runner for a flat configuration (FR-SETUP-001)
- [UC-SETUP-002](setup/UC-SETUP-002-prepare-runner-for-all-components.md): prepare the runner for every declared component (FR-SETUP-002 to 006)
- [UC-SETUP-003](setup/UC-SETUP-003-component-setup-fails-or-config-invalid.md): setup stops on a failing component or an invalid declaration (FR-SETUP-007, 008)
- [UC-SETUP-004](setup/UC-SETUP-004-learn-from-the-monorepo-guide-when-component-setup-runs.md): learn from the monorepo guide when component setup runs (FR-SETUP-009)
