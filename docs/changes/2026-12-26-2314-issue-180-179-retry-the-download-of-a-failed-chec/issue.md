# Issue #180 [#179] Retry the download of a failed check's log and show its error when it still fails

Part of #179

**Outcome**
The owner of a project sees a failed check read and handled by the factory even when GitHub does not serve its log at the first attempt (a usage-limited check then waits and re-runs on its own), and, when the log stays unreadable, reads in the stop comment why the factory could not fetch it.

**Situation**
At the merge stage the factory fetches the log of every failed check of the pull request (FR-CHECKS-008/-009, docs/specifications/pr-checks/functional.md). Today one failed or empty fetch makes the check unreadable, the error of the fetch is discarded, and the stop comment says only "its log could not be read" with the check's link. On #164 and #167 the fetch failed in the runner while the same request worked from a terminal, so the cause is unknown. Settled with the owner: retry the fetch a few times and show the error; do not re-run the check before asking.

**Visible behavior**
- A fetch that fails or returns no non-blank line is tried again, a few times with a growing pause; when a later attempt gets the log, the check is handled as any readable check (a usage-limited one waits for the reset and is re-run, a real failure goes back to implementation) and no stop mentions the failed attempts.
- When every attempt fails, the run stops as today (`factory:needs-input`, reason `checks`), and the comment gives, for each such check, the error of the last attempt (for example `HTTP 403: Resource not accessible by personal access token`), or says that the log was empty, besides its link.
- The run's log records each failed attempt with its error.

**Decision rules**
1. A check counts as unreadable only after the last attempt fails; the number of attempts and the pauses are bounded, so a run never waits more than a few minutes for one log.
2. The error shown is what GitHub or `gh` answered, trimmed to one line; a log that was fetched but empty is reported as "the log was empty".
3. A check without a job link is not fetched or retried; its stop says it has no link, as today.
4. Readable checks, cancelled checks and usage-limited checks behave as before (FR-CHECKS-001 to -014 unchanged otherwise).

**Acceptance examples**
- The fetch fails twice with `HTTP 502` and succeeds the third time with a usage-limit message → the run stops with `usage-limit` (`factory:waiting-limit`), not with `checks`.
- Every fetch fails with `HTTP 403: Resource not accessible by personal access token` → the stop comment line of that check contains that error and its link.
- Every fetch returns an empty log → the stop comment says the log was empty.
- A failed check without a link → no fetch is tried; the comment says it has no link.

**Feature path**
1. Open a pull request whose CI check fails and let the merge stage read it while GitHub refuses the log → the issue gets `factory:needs-input` and a stop comment naming the check, its link and GitHub's error.
2. Read the run's log → one line per failed attempt with its error.

**Out of scope**
- Re-running a check whose log stays unreadable before asking the owner (decided against: it costs a full CI run, evals 5-15 USD, without knowing the cause).
- Fixing the cause of the failed fetch in the runner (token permissions, GitHub): the error shown is meant to reveal it; any fix is a later change.

**Documentation**
- docs/OPERATING.md, "A check the factory could not read": the stop comment gives the error of the fetch; say how to read common ones (a 403 points at `FACTORY_TOKEN`'s Actions permission, a 5xx or an empty log at GitHub; re-run and comment).
- core/docs/WORKFLOW.md, merge stage row: the log of a failed check is fetched with retries, and an unreadable one is reported with the fetch's error.
- docs/specifications/pr-checks/functional.md: the retries and the error in the stop comment (new FRs after FR-CHECKS-014).
- CHANGELOG.md: a Changes entry in the next release.

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-27T08:54:44Z

The checks of PR #241 have finished and all pass. Continue with the merge.

