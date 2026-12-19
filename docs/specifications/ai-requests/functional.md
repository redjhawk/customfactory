# The factory's own work opened as AI requests in the owner's priority queue

## Purpose

The factory opens issues of its own: base bugs, review follow-ups and split sub-issues. Since #90 the supervisor launches only the use cases of a request with a priority, but a follow-up can outlive the request it came from (follow-up #76 of the closed loose bug #67): nothing places it in the queue. Every piece of work the factory opens must belong to a request: the owner's, or an **AI request** the factory opens itself with a priority the owner can change, behind the owner's own requests of the same priority. Use case 2 of #89 (issue #91).

## Actors

- **Owner**: reads and relabels the priority of AI requests, reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Factory**: during a run, opens base bugs, review follow-ups (triage) and split sub-issues.
- **Supervisor**: on each pass, chooses the request in focus and orders the candidates, as specified in `supervisor-queue-priority` (FR-QUEUEPRIO), with the rules below.

## Definitions

- **AI request**: an issue labelled `type:ai-request`, opened by the factory to hold one piece of its own work. Its **work** is its sub-issue, labelled `type:technical`. The factory never develops the AI request itself.
- **Owner request**: an issue labelled `type:request` and not `type:ai-request`.
- **Request**: an owner request or an AI request. Every rule of FR-QUEUEPRIO about requests (candidates, `no priority`, `priority won't`, conflicting priority labels, the request in focus, the queue order, the summary reasons) applies to AI requests as to owner requests, except where this specification says otherwise.
- **The request of an issue**: the open request the issue is a sub-issue of, directly or through any number of parent issues (a use case, a technical task, a split sub-issue). An issue under no open request **belongs to no open request**.
- **Base bug**: the issue the factory opens when the tests fail on the base branch, labelled `base-bug`; the change that found it waits for it to be closed, as today.
- **Factory priority**: the priority label the factory gave an AI request when it opened it.

## Scope

- Where the factory places each issue it opens (as the sub-issue of an existing issue, or as the work of a new AI request), and the labels it gives them.
- The priority the factory gives an AI request when it opens it.
- The order of the supervisor queue and the choice of the request in focus between owner requests, AI requests and base bugs.
- The summary lines (and `--dry-run`) about AI requests.
- The documentation of these rules and a `CHANGELOG.md` entry.

## Exclusions

- Removing the factory label `ai-dev` from the process (#92).
- Converting issues the factory opened before this change (#94): an open `base-bug` issue that is not the work of an AI request is still waited for and reused as today.
- Closing AI requests: like owner requests, the factory leaves them open; the owner closes them.
- Issues the owner opens outside a request (loose issues): unchanged from FR-QUEUEPRIO.
- The work of an AI request is opened by the factory only; an AI request is never split into use cases.

## Behaviour

### Where the factory opens its work

- **Follow-up of an issue that belongs to an open request**: when the triage opens a follow-up of the issue in development and that issue belongs to an open request, the follow-up is opened as today: a `type:technical` sub-issue of the issue in development, with no priority label. It counts for that request and follows its priority. No AI request is opened.
- **Follow-up of an issue that belongs to no open request** (a loose issue, an issue whose request is closed, or whose request cannot be read): the factory opens a new AI request for it, and the follow-up as a `type:technical` sub-issue of that AI request. One AI request per follow-up.
- **Base bug**: when the factory opens a base bug, it opens an AI request for it, and the base bug as a `type:technical` sub-issue of that AI request. The base bug keeps the `base-bug` label; since #92 it gets no factory label and is launched by the queue (FR-LAUNCH-008). The AI request carries neither. While a base bug is open, another change that finds the base branch failing waits for that base bug, and no second AI request is opened.
- **Split sub-issue**: opened as today, as a sub-issue of the issue it splits, with no priority label. It belongs to the request of that issue. No AI request is opened for it.
- A resumed or repeated run never opens a second AI request for the same follow-up or the same base bug.

### What an AI request looks like

- Labels: `type:ai-request` and exactly one priority label, its factory priority. No other label of the factory (not the factory label, not `base-bug`, not `type:technical`).
- Title: the title of its work.
- Body: that the factory opened it, why (base bug, or the review finding with its pull request and the issue it came from), its work issue, the factory priority given and the rule that gave it, and that the owner may change the priority label.
- The factory creates the labels `type:ai-request`, `priority:must`, `priority:should` and `priority:could` when they are missing, and leaves existing labels as they are.

### The factory priority

- `priority:must` for an AI request whose work blocks an issue in the factory: a base bug.
- `priority:should` for a follow-up the triage judges to be a bug (behaviour that will go wrong).
- `priority:could` for a follow-up the triage judges to be an improvement or documentation, and for a follow-up the triage does not judge.
- The factory adds the priority label only when it opens the AI request. It never adds, removes or changes a priority label afterwards, on any issue: an AI request whose label the owner changed or removed keeps the owner's choice at every later pass.
- Use cases, technical tasks, base bugs, follow-ups and split sub-issues never get a priority label from the factory.

### Queue order and focus

- **Base bugs first**: a base bug that is a candidate comes before every other candidate, whatever the priority of its AI request (`must`, `should` or `could`). It is never held by the request in focus, and its AI request never becomes the request in focus. A base bug whose AI request has the priority `wont`, no priority or conflicting priority labels is not launched, with the reason of FR-QUEUEPRIO.
- **The request in focus**: chosen as in FR-QUEUEPRIO-008 and 009 (highest priority first), and at the same priority an owner request before an AI request, then the lowest number.
- **The queue**: after base bugs, candidates are ordered by their request's priority (must, should, could), then owner requests' candidates before AI requests' candidates, then the place in the request's sub-issue list, then the ranking agent's order, then age. The ranking agent never moves a candidate ahead of one that comes before it by these rules.
- Candidates of no request still come after every candidate of a request (FR-QUEUEPRIO-012).

### The summary

- For each open AI request, the summary has one line with its number, its priority (`must`, `should`, `could`, `wont`, `no priority` or `conflicting priority labels`) and who set it: `set by the factory` when its only priority label is its factory priority, `set by the owner` otherwise. For example `ai-request #131: should, set by the factory`.
- The queue line shows a candidate of an AI request with its priority and `ai-request`, for example `#132 (should, ai-request)`, and a base bug as `base bug`, for example `#133 (base bug)`.
- The work of an AI request that is not launched is listed on a `not launched` line with its reason, as in FR-QUEUEPRIO (for example `priority won't`).
- These lines appear when the queue lines appear (FR-QUEUEPRIO), including with `factory supervise --dry-run`, which opens, labels and comments nothing.

## Failure flows

- The AI request cannot be opened (GitHub refuses, network): for a base bug, the run stops as today when the base bug cannot be opened, saying the AI request could not be opened; for a follow-up, the failure is recorded in the change's follow-ups file as today for a follow-up issue that could not be opened, and the run goes on.
- The AI request is opened but its work cannot be opened: the failure is reported as above; the AI request stays open with no work and is never in focus (FR-QUEUEPRIO-010).
- **Base bug opened again after such a failure** (#143): when the factory next needs to open a base bug (a rerun of the same change or another change finding the base branch failing) and no `base-bug` issue is open, it first looks for an **empty base-bug AI request**: an open `type:ai-request` issue whose factory priority is `must`, whose body names no work (no `Work: #N` line) and which has no sub-issue. When one exists, the factory opens no new AI request: it opens the base bug as the work of that AI request (the lowest-numbered one when there are several), sets that AI request's title to the base bug's title, names the base bug in its body and makes the base bug its sub-issue. It leaves that AI request's priority labels as they are (FR-AIREQ-009). When none exists, it opens a new AI request as above. An AI request whose factory priority is `should` or `could` (a follow-up's) and a closed AI request are never reused for a base bug.
- **Base bug linked before anything that can stop the run** (#144): once the base bug is opened, the factory names it in its AI request's body and makes it that AI request's sub-issue before any other step of the run that can fail and stop it. A run that stops after the base bug is opened (for example while marking the change as waiting) therefore leaves the base bug the work of its AI request; a rerun reuses the open base bug and would never link it. Since #92 the base bug is opened with all its labels at once, so no label step comes between its opening and the link.
- The work cannot be linked as a sub-issue of its AI request: logged, as today for any sub-issue link; the work's body says `Part of #<AI request>`.
- A label cannot be created: the issue is opened with the labels that exist; the summary then shows its AI request as `no priority` if the priority label is missing.
- **One attempt to open an AI request** (#145): after creating the missing labels, the factory checks whether its priority label exists in the repository, then asks GitHub once to open the AI request: with the priority label when it exists, without it only when the check says it does not exist. When the check itself cannot be read, the priority label is included. When that single attempt fails (refusal, timeout, server error), the factory never asks again without the priority label: the AI request is reported as not opened, with the failure flows above. A timeout after GitHub actually opened the issue therefore never leaves a second AI request without a priority label (which the supervisor would hold as `no priority` and the summary would show as `set by the owner`).

## Requirements

- **FR-AIREQ-001**: When the triage opens a follow-up of an issue that belongs to an open request, the follow-up is a `type:technical` sub-issue of the issue in development, carries no priority label, and no AI request is opened.
- **FR-AIREQ-002**: When the triage opens a follow-up of an issue that belongs to no open request, the factory opens one new issue labelled `type:ai-request` for it, and the follow-up as a `type:technical` sub-issue of that AI request.
- **FR-AIREQ-003**: When the factory opens a base bug, it opens an AI request for it, and the base bug, labelled `base-bug` and `type:technical` (no factory label, FR-LAUNCH-008), as a sub-issue of that AI request; the AI request carries neither `base-bug` nor a stage label.
- **FR-AIREQ-004**: A split sub-issue is opened as a sub-issue of the issue it splits, carries no priority label, and no AI request is opened for it; it belongs to the request of the issue it splits.
- **FR-AIREQ-005**: Resuming or repeating a run never opens a second AI request for the same follow-up or base bug; while a base bug is open, no other base bug or AI request for a base bug is opened.
- **FR-AIREQ-006**: An AI request opened by the factory carries `type:ai-request` and exactly one priority label: `priority:must` for a base bug, `priority:should` for a follow-up the triage judges a bug, `priority:could` for a follow-up judged an improvement or documentation or not judged.
- **FR-AIREQ-007**: An AI request's title is its work's title, and its body says that the factory opened it, why, its work issue, the priority given with its rule, and that the owner may change the priority label.
- **FR-AIREQ-008**: The factory creates the labels `type:ai-request`, `priority:must`, `priority:should` and `priority:could` when missing, and does not modify existing labels.
- **FR-AIREQ-009**: The factory adds a priority label only to an AI request, only when opening it, and never adds, removes or changes a priority label on any issue afterwards. The one exception is the priority migration of `factory update` on owner requests (FR-PRIOMIG-002 to 006), which never touches an AI request's priority label.
- **FR-AIREQ-010**: An AI request is never launched itself, and FR-QUEUEPRIO-001 to 016 apply to it and its work as to an owner request and its use cases, except as FR-AIREQ-011 to 013 say.
- **FR-AIREQ-011**: A base bug that is a candidate, whose AI request has the priority `must`, `should` or `could`, comes before every other candidate in the queue, is never held by the request in focus, and its AI request is never the request in focus.
- **FR-AIREQ-012**: Between requests of the same priority, an owner request is chosen as the request in focus before an AI request, whatever their numbers.
- **FR-AIREQ-013**: Among candidates whose requests have the same priority, those of owner requests come before those of AI requests, before the sub-issue place, the ranking agent's order and age are applied.
- **FR-AIREQ-014**: The summary has one line per open AI request with its number, its priority (or `no priority`, `conflicting priority labels`) and `set by the factory` when its only priority label is the one the factory gave it, `set by the owner` otherwise.
- **FR-AIREQ-015**: The summary's queue line shows a candidate of an AI request as `#N (<priority>, ai-request)` and a base bug as `#N (base bug)`.
- **FR-AIREQ-016**: `factory supervise --dry-run` prints the AI request lines and the queue line of FR-AIREQ-014 and 015, and opens, labels and comments nothing.
- **FR-AIREQ-017**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md` and `docs/GLOSSARY.md` describe the `type:ai-request` type, when the factory opens one, the priority it gives, that the owner may change it and the factory never does, and the order against owner requests and base bugs; `CHANGELOG.md` has an entry for the change.
- **FR-AIREQ-018**: When the factory opens a base bug, no `base-bug` issue is open and an empty base-bug AI request exists (open, `type:ai-request`, factory priority `must`, no `Work: #N` line in its body and no sub-issue), it opens no new AI request: the base bug becomes the work of the lowest-numbered such AI request, whose title becomes the base bug's title, whose body names the base bug, and whose priority labels are not changed. An AI request with another factory priority, with work named in its body or a sub-issue, or closed is never reused.
- **FR-AIREQ-019**: An offline test makes the base bug's creation fail after its AI request was opened, reruns, and checks that the rerun opens exactly one base bug, opens no second AI request, and makes the base bug the work of the first AI request; `CHANGELOG.md` has an entry for the fix.
- **FR-AIREQ-020**: When the factory opens a base bug, the base bug is named in its AI request's body (`Work: #N`) and made its sub-issue before any later step of the run that can fail and stop it; no label or other edit of the base bug comes between its opening and that link. An offline test opens a base bug (new and reused AI request), makes the first GitHub write after the link fail so that the run stops, and checks that the base bug was still made the sub-issue of its AI request and named in its body.
- **FR-AIREQ-021** (#161): The offline tests of FR-AIREQ-020's release keep checking that `CHANGELOG.md` has a `## 1.2.2` section saying the base bug is linked to (made a sub-issue of) its AI request, and never require `core/VERSION` to equal `1.2.2`: they pass unchanged when a later release sets `core/VERSION` above `1.2.2` with a matching `CHANGELOG.md` section, and fail when `core/VERSION` is below `1.2.2`.
- **FR-AIREQ-022** (#145): When the factory opens an AI request, it asks GitHub to create the issue exactly once. The request carries the priority label when that label exists in the repository or its existence cannot be read, and leaves it out only when the repository is read and has no such label. A failed creation is never retried, with or without the priority label; the AI request is then reported as not opened (Failure flows).
- **FR-AIREQ-023** (#145): Offline tests check that (a) when the priority label exists and the creation of the AI request fails, no second creation is attempted and the AI request is reported as not opened; (b) when the priority label does not exist, the AI request is created once, without the priority label; `CHANGELOG.md` has an entry for the fix.

## Acceptance criteria

- Owner request #118 `priority:must` with a ready use case, and base bug #133 (work of AI request #131, `priority:must`) a candidate → #133 comes first in the queue.
- Owner request #118 `priority:should` and AI request #131 `priority:should`, both with a ready candidate and nothing in the factory → #118 is in focus; #131's work is listed `request #118 comes first`.
- AI request #131 opened `priority:should`; the owner relabels it `priority:could` → its work waits behind every `should` request's candidates; the next supervisor pass leaves the label `priority:could`, and the summary shows `ai-request #131: could, set by the owner`.
- The owner relabels AI request #131 `priority:wont` → `factory supervise --dry-run` lists its work as not launched with `priority won't`.
- The triage opens a follow-up of a use case of open request #89 → the follow-up is a `type:technical` sub-issue of that use case, with no priority label; no AI request is opened.
- The triage opens a follow-up, judged an improvement, of the loose bug #67 after it is closed → a new AI request labelled `type:ai-request` and `priority:could`, holding the follow-up as its `type:technical` sub-issue.
- The tests fail on the base branch during the run of #140 → an AI request labelled `type:ai-request` and `priority:must` is opened, holding the base bug labelled `base-bug` and `type:technical`; #140 waits for the base bug; the summary shows `ai-request #N: must, set by the factory`.
- A repository without the `type:ai-request` label → the factory creates it when it opens its first AI request.
- The run of #140 opens AI request #150 (`priority:must`) for a base bug, then GitHub refuses the base bug and the run stops; the rerun of #140 opens base bug #151 as the work of #150, titled like #151, with `Work: #151` in its body; no AI request #152 is opened.
- The owner relabelled the empty AI request #150 `priority:could` before the rerun → #150 is still reused (its factory priority is `must`) and keeps `priority:could`.
- The run of #140 opens AI request #150 and base bug #151, then fails to mark #140 as waiting and stops → #151 is a sub-issue of #150 and #150's body has `Work: #151`.
- A later release sets `core/VERSION` to `1.3.0` and adds a `## 1.3.0` section above `## 1.2.2` in `CHANGELOG.md` → `tests/run.sh` passes with no edit to the tests of #144; `core/VERSION` set to `1.2.1` → the check of FR-AIREQ-021 fails.
- The label `priority:should` exists; GitHub times out on the creation of a follow-up's AI request → the factory makes no second creation; the follow-up is recorded as not opened in the follow-ups file; no AI request without a priority label appears.
- The label `priority:could` cannot be created and does not exist → the AI request is opened once, labelled only `type:ai-request`; the summary shows it as `no priority`.
- Only an empty AI request with factory priority `could` (a follow-up whose creation failed) is open → the base bug gets a new `priority:must` AI request; the `could` one is left as it is.
