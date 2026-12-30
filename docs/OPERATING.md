# Operating the factory

Day-to-day use once the factory runs on GitHub ([GITHUB.md](GITHUB.md)). The reference of the stages and gates is `.factory/core/docs/WORKFLOW.md`.

## Giving it work

- **One issue, one pull request.** Write issues that a person who was not in the conversation could build: intention, expected behaviour, business rules, acceptance criteria, a feature path (the journey a user takes to see it work), what is out of scope, what it depends on. `/factory-request` interviews you, one question per message with its recommended answer, and writes them; each use case has a Documentation section (the user documentation it updates, or `none` with the reason, and its changelog entry).
- **Priority**: `/factory-request` asks the priority of your request (`must`, `should`, `could` or `wont`) and labels the request with it, `priority:<level>`; its use cases carry no priority label. The installer and `factory doctor` create the four labels `priority:must`, `priority:should`, `priority:could` and `priority:wont` when missing.
- **Three kinds of issue**, told apart by a label and nested as GitHub sub-issues: `type:request` is your need as you asked it (a parent, never developed); `type:use-case` are its slices, sub-issues of the request, each one pull request; `type:technical` are the tasks the factory opens itself (review follow-ups, as sub-issues of the use case they came from, and `base-bug` fixes). `/factory-request` creates the request and its use cases. Titles say where an issue comes from: a use case starts with its request (`[#10] Apply a discount code`), a technical task with its request and use case (`[#10 › #11] Round the discount down`, or `[#11]` when the use case has no request). Issues opened before 0.4.0 get these titles with `.factory/core/bin/factory migrate titles --apply` (`core/docs/UPDATING.md`).
- **Split a request without the interview**: label a request you opened `factory:tickets` (`FACTORY_TICKETS_LABEL`). factory-tickets.yml has an agent write its use cases, or questions posted on the request (answer them and label it again), and creates them with `FACTORY_TOKEN` as `[#<request>] …` issues labelled `type:use-case`, sub-issues of the request, with their `Blocked by` sections. A request with sub-issues already is not split again. Locally: `.factory/core/bin/factory tickets <request>`.
- **Small changes**: label the issue `factory:small` too (`FACTORY_SMALL_LABEL`), before or during its run. It skips the use cases and the technical specification; everything else runs. Use it for a wording fix, one rule, a change to one function ([COSTS.md](COSTS.md)).
- **Launching**: the supervisor's queue launches the next ready issue by dispatching the factory workflow with its number: opened by you, never in the factory, not blocked by an open issue, not labelled for a human. No label starts a run. With the supervisor off, issues are launched only by hand.
- **Launch one by hand**, whatever the queue says: a dispatch of the factory workflow, `gh workflow run factory.yml -f issue=<n>` (or Actions → factory → Run workflow), as the repository owner; or locally `.factory/core/bin/factory run <n>`. It starts or resumes that issue at once, outside the supervisor: `FACTORY_MAX_ACTIVE` (even `0`), the order, `factory-hold` and dependencies do not apply, so mind the changes already in development.
- **In the factory**: an issue is in the factory while it is open, has a stage label (`factory:<stage>`; the owner's `factory:small` and `factory:tickets` are not stage labels) and no `factory-hold`. Only such an issue is resumed by your comment or by the supervisor.
- **The factory's own work** goes in **AI requests**: an issue labelled `type:ai-request` that holds one piece of work as its `type:technical` sub-issue. The factory opens one for every base bug, and for a review follow-up of an issue that belongs to no open request (a follow-up of an issue of an open request stays its sub-issue). It labels the AI request once, when it opens it: `priority:must` for a base bug, `priority:should` for a follow-up the triage judges a bug, `priority:could` for an improvement or documentation. The owner may change or remove that label, and the factory never changes it again. A base bug goes first in the queue, ahead of every request; otherwise AI requests share the MoSCoW order of your requests, and at the same priority your owner requests go first. The supervisor's summary and `factory supervise --dry-run` show `ai-request #131: should, set by the factory` (or `set by the owner`).
- **Order** by the MoSCoW priority of the request. Label each request with one of four labels: `priority:must`, `priority:should`, `priority:could` or `priority:wont`. Priority is set only on requests: their use cases inherit it, and a priority label on a use case or any other issue is ignored. A request with no priority (none of `priority:must`, `priority:should` or `priority:could`) has none of its use cases launched. The use cases of a `must` request go first, then `should`, then `could`; within a priority, by their place in the request's sub-issue list, then a ranking agent orders by blocking bugs, dependencies, size and age. **Dependencies** come from GitHub's "blocked by" relationships and from `Blocked by` / `Depends on` sections in the body: a blocked issue waits.
- **One request at a time**: the request in focus is the one with the highest priority among the requests with an issue in the factory, or, when none has one, among those with a use case ready to launch; it keeps the focus while it has a candidate or an issue in the factory that goes on without the owner, so a request labelled `priority:must` meanwhile waits for it. The use cases of other requests wait. When every open issue of the request in focus waits for a person and it has no candidate, the focus passes to the next request, and the summary says so (`request #118 waits for the owner (#196, #193, #134); next: request #122`); the focus comes back by the same order once the request has work again. Repository variable `FACTORY_QUEUE_BY_REQUEST=off` turns the focus off; the priority and the order stay.
- **Not now**: a `priority:wont` request stays open, and none of its use cases is launched. A request with two or more priority labels has none of its use cases launched until you keep one.
- **Keep one out** with `factory-hold`: it sets one issue aside, such as one use case, while the rest of its request goes on. Triage labels `ready-for-human`, `needs-info` and `needs-triage` keep an issue out by default.
- **Why an issue waits**: the supervisor's summary gives each issue it left out one reason. The priority reasons are `no priority` (its request has no priority label), `priority won't` (its request is `priority:wont`), `conflicting priority labels` (its request has two or more) and the note `priority only applies to requests` (a priority label on an issue that is not a request, ignored).

## Following a change

- **The progress comment** on the issue shows the whole change at a glance: every stage it goes through, in order, as pending ⬜, running 🔄 (in bold, with its attempt and round), passed ✅, failed ❌, stopped waiting for you ⏸, or skipped (struck through, with the reason: `small change`, `no split`…). The factory posts it once and edits it at every change of state, in this run and in every later one; it never posts a second one. Each stage that ran links to the Actions run that ran it: click it and open the `Factory` step to read that stage's log group. When a change goes back to an earlier stage, a new `Round <r> · back to <stage>` section starts below, and the earlier ones keep their states and links.
- **Finding a failure from the issue**: in the progress comment, the failed stage shows ❌ and its reason (`gate failed`, `blocked`, `usage limit`, `error`); a gate failure has a collapsed block under it with the last lines of the gate's output. Click the stage for its full log. The stop comment below says what to do next (see [When it stops](#when-it-stops)).
- **How long each stage took**: in the progress comment, a finished stage shows its duration in parentheses after its name (`✅ tests (4m)`, `❌ implement (12m) gate failed`), from the start of its agent to the end of its gate, added up over its attempts and runs; a running, pending or skipped stage shows none. In GitHub Actions, each run's summary page (the job summary) holds the table `Stages of #<issue>`: one row per stage attempt that run executed, with the columns `Stage`, `Attempt`, `Round`, `Result`, `Duration` and `Log` (a link to the run, where the `Factory` step holds that attempt's group). A run that crashes still writes the rows it reached; a run that ends before any stage says `No stage ran in this run.`
- The issue's `factory:<stage>` label says where it is. Each stage commits to the branch `ai-dev/issue-<n>`; the change folder `docs/changes/<date>-issue-<n>-<slug>/` holds its state, the test cases, the reviews and triages, the follow-ups.
- **Reading a run's log**: in the run's `Factory` step, each stage attempt is a collapsible group named `<stage> · attempt <a> · round <r>` (`implement · attempt 2 · round 1`), in the order they ran; the one in progress grows live. A retried stage has one group per attempt, and a failed gate is the last line of its group. Lines between stages (a skipped stage, why the run stopped) stay outside the groups. Round `N` is the work up to the `N`-th review and its triage. A local run prints `=== <group name> ===` before each stage attempt.
- The pull request carries the evidence (gates passed, the feature path's report) and the merge danger: whether it is a one-way door, and the areas it touches.
- Non-blocking review findings become a note in the change's `followups.md`, or a `type:technical` sub-issue of the issue in development when the triage named the consequence of leaving them.
- **When a request closes**: a request closes by itself once all its work is in a published release: every sub-issue, at any depth, is closed (completed or not planned), and the earliest published release whose tag contains every merged pull request of that work names it. The supervisor posts a comment `Released in vX.Y.Z` that lists each sub-issue with its pull requests, sets the milestone `vX.Y.Z` on the request, and closes it; the version is in both the comment and the milestone. Until a release contains all the work, the request stays open and the supervisor's summary shows `#<n> finished, waiting for a release`. In a repository with no published release, it closes with a comment that says no release names it, and no milestone. To list a release's requests, open Issues → Milestones → `vX.Y.Z`. A request you reopen stays open until it gets a new sub-issue.

## When it stops

Every stop is a comment on the issue that says why, and a label. **Any comment of yours on the issue resumes it** from the stage where it stopped, with your comment as input, as long as the issue is in the factory (its stage label is on it and it has no `factory-hold`); a comment on any other issue starts nothing. The supervisor resumes the stops marked "by itself".

| Label | Reason | What happened | What to do |
|---|---|---|---|
| `factory:needs-input` | `questions` | the specification needs functional decisions, or the technical specification needs a new package (see [Answering a dependency question](#answering-a-dependency-question)) | answer the numbered questions in a comment |
| | `declined` | the request crosses the project's boundary or an accepted decision | change the request, or confirm in a comment that it should be built |
| | `gate` | a stage's output failed its gate twice (the supervisor first tries a repair) | read the gate's output in the comment; say how to proceed, or fix the cause on the base branch |
| | `test-problem` | the developer reported, a second time, that a locked test is wrong | say who is right: the test or the specification |
| | `verify` | the feature path still fails on the running system after two returns to implementation | read the findings; clarify the behaviour or the feature path |
| | `max-rounds` | blocking review findings after six review rounds | say how to resolve the findings |
| | `checks` | the pull request's own checks still fail, never finish, or failed with a log the factory could not read | open each check's link and read its log, then see [A check the factory could not read](#a-check-the-factory-could-not-read) |
| | `security` | `project_security_scan` failed | fix the vulnerability or the scanner, then comment |
| | `agent-limit` | an agent reached its turn limit (`FACTORY_MAX_TURNS`) or its budget (`FACTORY_MAX_BUDGET_USD`) before finishing; it is not retried, since the same session would reach it again | read its log in the run's artifact: split the issue if the change is too large, or raise the limit if the agent was making progress; then comment |
| `factory:needs-input` | `conflict` | a requirement of the change contradicts a project rule (`AGENTS.md`, a project skill, a decision record); the report names both, and the specifications are as they were | change the requirement or the rule on the base branch, then comment |
| `factory:needs-human` | `dependency` | the change needs something from outside the repository: a package, or third-party files to add as published (agents have no network) | add it on the base branch (manifests are yours), then comment |
| | `sensitive` | the pull request changes files the factory never merges (CI, the factory, agent instructions, skills, dependencies, your protected paths) | its checks already pass: review and merge it by hand |
| | `one-way` | the pull request contains a change that is hard to undo (a migration, your one-way pattern) | its checks already pass: review the change and how to undo it (a migration's rollback), then merge by hand |
| | `merge-conflict` | merging the base branch into the change failed and the merge agent could not resolve it, a sensitive file conflicts, a locked test file conflicts where a side changed existing test lines (named in the comment; a conflict where both sides only added test lines is merged keeping both), or markers were left. Also at the merge stage, where the factory updates a ready branch that is behind the base branch: a third conflict after 2 resolved ones (the comment names the files and the base commits that caused them), a locked test changed by a side, a sensitive file or markers left (the comment says which and names the file). The supervisor never relaunches it, except once after an update (below) | resolve it on the branch, push, comment |
| | `merge-failed` | `gh pr merge` failed while the branch is up to date with the base branch (branch protection, a required review or check) | fix the cause or merge by hand; the supervisor also retries |
| `factory:blocked` | `blocked-env` | a command could not run (a missing tool, a sandbox error), or the system did not start for verify | the supervisor repairs it; otherwise fix the runner or `project_start` |
| `factory:needs-input` | `feature-path` | the feature path asks the verify stage for steps its tools cannot run (a restart, another configuration, time passing) | edit `feature-path.md` on the branch, or say in a comment which steps to skip |
| `factory:waiting` | `waiting-issue` | a specification, the tests or the code need another issue's change, which is not on the base branch yet | nothing: it resumes when that issue is closed; merge its pull request |
| `factory:waiting` | `base-bug` | the whole suite fails on the base branch too; an issue was opened to fix it | nothing: it resumes when that issue is closed |
| `factory:waiting-limit` | `usage-limit` | the AI account hit a limit | nothing: it resumes after the reset |
| `factory:failed` | `error` | anything else (a crash, a failed command) | nothing at first: the supervisor retries three times, then repairs; read the run's log if it gives up |

### Answering a dependency question

When the technical specification needs a package the project does not have (or another version of one), `techspec` stops with a dependency question: the package and its version, the `FR-` IDs it serves, the alternative with what the project already has and its cost, a recommendation, and any project rule it goes against. Dependency manifests are yours: agents never edit them.

- To accept: add the package on the base branch, then answer in a comment (for example `accepted, use pino 9.1.0`). The technical specification plans with it.
- To decline: answer in a comment without adding the package (for example `use console`). The technical specification plans the alternative.
- Any other answer (a third option, no answer to that question) gets a new dependency question that quotes it.

### A check the factory could not read

At the merge stage the factory reads the log of every failed check of the pull request. When it reads it, it decides alone: a failure of the change goes back to implementation, and a check stopped by the AI account's usage limit waits for the reset (`factory:waiting-limit`) and is re-run. A failed or empty fetch of the log is tried again a few times, with a growing pause (about a minute in all), and the run's log has one line per failed attempt with its error. When the last attempt fails too, the stop comment says `its log could not be read`, gives the fetch error of the last attempt (what GitHub or `gh` answered, on one line, or `the log was empty`) and the check's link; only you can tell which case it is.

The fetch error points at the cause:

- `HTTP 403` (for example `Resource not accessible by personal access token`): the token cannot read Actions logs. Give `FACTORY_TOKEN` the Actions permission (read; write to let the factory re-run checks).
- `HTTP 5xx` (`502`, `503`, …) or `the log was empty`: GitHub did not serve the log. Re-run the check, or wait and comment.
- `HTTP 404`: the job or its log is gone (expired, or the run was deleted). Re-run the check.

In every case, re-run the check when needed, then comment as in step 3 below.

1. Open the link, or read the log from a terminal: `gh api repos/<owner>/<repo>/actions/jobs/<job>/logs`, where `<job>` is the number after `/job/` in the link. `gh run view --log` can print nothing for a run that the API still serves.
2. Decide from the log:
   - **The change is at fault** (a test or a scenario that fails on this change): say so in a comment on the issue, with the failing lines; the next run reads the checks again and sends the failure back to implementation.
   - **The check could not run** (the AI account's limit, `You've hit your … limit`; a runner or network error; a cancelled job): wait for the limit's reset if there is one, re-run the check, and wait until it passes. Re-run it with **Re-run failed jobs** on the check's page, or `gh run rerun <run> --failed`, where `<run>` is the number after `/runs/` in the link.
   - **The check failed by chance** (the `evals` check, whose agents vary: one scenario below its bar in one run, on a prompt the change does not touch): re-run it the same way.
3. Comment on the issue once the checks pass, for example `the evals failed on the usage limit; re-run, they pass now`. The comment resumes the merge stage, which reads the checks again. Comment only after the re-run ends: a check still running when the merge stage reads it makes the stage wait, and one that does not end within `FACTORY_CHECKS_TIMEOUT` stops the run again.

In the `evals` check, scenarios cut short by the usage limit print `INFRA:` lines (`stopped by the Claude usage limit`, `agent … failed`) and then count as `0/1 ← BELOW`, so many scenarios fail at once at a cost near `0.00$`. That is the limit, not the change.

If the branch also conflicts with the base branch, comment anyway: at the merge stage the factory updates the branch from the base branch, its merge agent resolves the conflict, and the suite, the checks and (when the agent resolved files) one more review round run again before the merge; or it stops with `merge-conflict`. After a resolution, read its comment on the issue: a block marked `Base side kept, please review` is one where the change's behaviour was dropped for the base's.

When the supervisor gives up (a repair could not fix the cause), the issue gets `factory:needs-human` and a comment with the repair agent's diagnosis: what it found and what you have to do.

**After an update.** An issue the factory gave up on, or that stopped with a merge conflict, is tried once more after an update to a newer version: the supervisor comments that the factory went from one version to the other and resumes it where it stopped, before launching new issues. It tries each issue once per installed version; if that try stops again, the issue waits for you as before. Questions, one-way doors, sensitive files, runs cancelled by hand and the other stops that wait for your decision still need you: an update never resumes them. Stops recorded before the factory noted their version also wait for you.

## The supervisor

It runs whenever a factory or repair run ends and about every 15 minutes. Its summary (in the workflow run) lists each issue, what it decided and why, the queue, and the issues it left out. `factory supervise --dry-run` prints the same decisions locally without acting.

Three repository variables slow or stop it, and only one stops it:

| Variable | Launches new issues | Resumes stopped runs | Use it to |
|---|---|---|---|
| `FACTORY_SUPERVISOR=off` | no | no | stop the factory doing anything on its own: an emergency brake while something goes wrong, near the AI account's limit, or to launch every issue by hand |
| `FACTORY_MAX_ACTIVE=0` | no | yes | let the work in progress finish without starting anything new |
| `FACTORY_SUPERVISOR_LOOP=off` | yes | yes | save Actions minutes on a private repository: the supervisor still runs whenever a run ends and on GitHub's 15-minute schedule (best effort), only the job that sleeps 13 minutes to dispatch the next pass goes |

`FACTORY_SUPERVISOR_LOOP=off` costs only punctuality: a wait with no run ending in between, such as a usage limit's reset, then depends on GitHub's schedule, which can run late or skip. On a public repository the loop costs no billed minutes, so keep it on. **More at once**: `FACTORY_MAX_ACTIVE=2` (changes can then conflict with each other).

- **Repairs**: a technical stop that a relaunch would not cure starts a repair agent, which fixes the cause on the base branch (this project's code, tests, docs or `.factory/local/`) and merges it only when the whole suite passes. Repairs show up as pull requests `fix(factory): repair the stop of #<n>`; read them, they say what agents got wrong.

## Health and cost

- `factory doctor` after every change to the configuration and every update.
- Costs: [COSTS.md](COSTS.md) (tokens: what is on by default, what to turn on, how to measure a run) and [GITHUB.md](GITHUB.md#costs) (Actions minutes). Usage limits pause the factory; see "Account limits" in WORKFLOW.md.
- Updates: [UPDATING.md](../core/docs/UPDATING.md).
