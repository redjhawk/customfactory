# The supervisor queue ordered and gated by the MoSCoW priority of requests

## Purpose

Today the supervisor orders its queue by the optional `priority:high`/`priority:low` labels of any issue, then by a ranking agent, and the request in focus is the lowest-numbered one. Launching a use case costs 5-15 USD. The owner must decide which request the factory develops next with one label on the request, and the supervisor must launch no use case of a request without a priority. Use case 1 of #89 (issue #90).

## Actors

- **Owner**: labels requests with their priority, sets one use case aside with `factory-hold`, reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, chooses the request in focus, the candidates and their order, launches the next ones, and writes its summary.

## Definitions

- **Request**: an open issue labelled `type:request`. Its **use cases** are its sub-issues; a technical task (a sub-issue of a use case) counts for the request of its use case, as today.
- **Priority label**: any label that starts with `priority:`. The four **priorities** are `priority:must`, `priority:should`, `priority:could` and `priority:wont`, ranked must > should > could; `wont` is never launched.
- **A request's priority**: the one priority label it carries. A request with no priority label, or whose only priority label is none of the four, has **no priority**. A request with two or more priority labels has **conflicting priority labels**.
- **Issue in the factory**: an open issue with a stage label (`factory:<stage>`) and without `factory-hold` (FR-LAUNCH-005; before #92, the factory label `ai-dev`).
- **Request in focus**: the one request whose use cases the supervisor launches in a pass.
- **Summary**: the lines the supervisor prints and appends to the Actions job summary on each pass, also printed by `factory supervise --dry-run`.

## Scope

- Which use cases of a request are candidates, the request in focus, the queue order, and the summary lines of each supervisor pass, including `--dry-run`.
- The documentation of these rules, and the removal of every mention of `priority:high`/`priority:low`.

## Exclusions

- Issues the factory creates (base bugs) and loose issues (issues of no request): their gating is the next use case of #89. In this change they stay candidates as today, are never held by the request in focus, and come after the use cases of the request in focus.
- Removing the factory label `ai-dev` from the process (a later use case).
- Due dates, or any order within one priority other than the one below.
- Stopping or pausing anything already in the factory: a label change never stops a run.

## Behaviour

### Which use cases are candidates

- A use case is a candidate only when its request has the priority `must`, `should` or `could`, and the use case meets the existing conditions (trusted author, never in the factory, no excluding label, nothing it waits for is open).
- A request with no priority: none of its use cases is launched; each is listed in the summary as not launched, reason `no priority`.
- A request labelled `priority:wont`: the request stays open and untouched; none of its use cases is launched; each is listed as not launched, reason `priority won't`.
- A request with two or more priority labels (for example `priority:must` and `priority:could`, or `priority:must` and `priority:high`): none of its use cases is launched; each is listed as not launched, reason `conflicting priority labels`.
- A priority label on any issue that is not a request (a use case, a technical task, a loose issue, a base bug) is ignored: the issue is treated as if it did not carry it, and the summary has a line for the issue with the reason `priority only applies to requests`.
- A use case labelled `factory-hold` is not launched and is listed as not launched, reason `label factory-hold`; the other use cases of its request go on.
- Each issue that is not launched appears once in the summary, with one reason. A priority reason (`no priority`, `priority won't`, `conflicting priority labels`) is given before a dependency reason (`blocked by #N`) or a focus reason (`request #N comes first`).

### The request in focus

- When one or more requests have an issue in the factory, the request in focus is, among them, the one with the highest priority, then the lowest number. It keeps the focus until it has no issue left in the factory: a request that later gets a higher priority does not take the focus from it.
- Otherwise, the request in focus is, among the requests with a candidate use case, the one with the highest priority, then the lowest number.
- A request whose open use cases are all labelled `factory-hold`, all closed, or a mix of the two, is never in focus; neither is a request with the priority `wont`, no priority, or conflicting priority labels. Its issues already in the factory go on as before.
- Use cases of other requests are not launched while the request in focus has candidates or an issue in the factory; they are listed with the focus reason, as today.

### Queue order

- The candidates are ordered by: the priority of their request (must, should, could), then their place in their request's sub-issue list, then the ranking agent's order, then age. The ranking agent never moves a candidate ahead of one whose request has a higher priority.
- Candidates of no request (base bugs, loose issues) come after every candidate of a request.
- With `FACTORY_QUEUE_BY_REQUEST=off` there is no request in focus, but the candidate rules and the order by priority above still apply.

### When a change applies

- A label added, removed or changed on a request or a use case applies at the next supervisor pass. Nothing running is stopped or relabelled because of it.

### The summary

- The queue line of the summary lists the candidates in order, each with its request's priority (`must`, `should` or `could`), for example `#120 (must)`; a candidate of no request shows no priority.
- Every exclusion reason above appears on a `not launched` line of the issue it concerns.
- The launch comment the supervisor posts on a launched issue no longer quotes a `priority:high`/`priority:low` label.
- `factory supervise --dry-run` prints the same summary and launches, labels and comments nothing.
- The exclusion lines appear on every pass, also with no free place or during a usage limit (FR-HELDLIST); the queue line shows an order only when the supervisor has a free place to launch.

## Failure flows

- When the request of a use case cannot be read (GitHub refuses or the network fails), the use case is treated as an issue of no request, as today.
- When the ranking agent fails, the order falls back to priority, then sub-issue place, then age; the summary says the queue goes by age, as today.

## Requirements

- **FR-QUEUEPRIO-001**: A use case is launched only when its request carries exactly one priority label and it is `priority:must`, `priority:should` or `priority:could`.
- **FR-QUEUEPRIO-002**: The use cases of a request with no priority label, or whose only priority label is none of the four priorities, are not launched, and each is listed in the summary as not launched with the reason `no priority`.
- **FR-QUEUEPRIO-003**: The use cases of a request labelled `priority:wont` are not launched, and each is listed as not launched with the reason `priority won't`; the supervisor does not close, comment on or relabel the request.
- **FR-QUEUEPRIO-004**: The use cases of a request with two or more priority labels are not launched, and each is listed as not launched with the reason `conflicting priority labels`.
- **FR-QUEUEPRIO-005**: A priority label on an issue that is not a request changes neither whether the issue is launched nor its place in the queue, and the summary has a line for that issue with the reason `priority only applies to requests`.
- **FR-QUEUEPRIO-006**: A use case labelled `factory-hold` is not launched and is listed as not launched with the reason `label factory-hold`; the other use cases of its request remain candidates in their order.
- **FR-QUEUEPRIO-007**: Each issue not launched in a pass appears on exactly one `not launched` line; a priority reason takes precedence over a dependency reason and a focus reason.
- **FR-QUEUEPRIO-008**: When requests have an issue in the factory, the request in focus is the one among them with the highest priority, then the lowest number; a request without an issue in the factory never takes the focus from it, whatever its priority. A request that only waits for people is left out of this choice (FR-FOCUSWAIT-001).
- **FR-QUEUEPRIO-009**: When no request has an issue in the factory, the request in focus is the one with the highest priority, then the lowest number, among the requests with a candidate use case.
- **FR-QUEUEPRIO-010**: A request with the priority `wont`, no priority, conflicting priority labels, or whose open use cases are all labelled `factory-hold` or closed, is never in focus; its issues already in the factory are not stopped.
- **FR-QUEUEPRIO-011**: The queue orders candidates by their request's priority (must, then should, then could), then their place in the request's sub-issue list, then the ranking agent's order, then age; the ranking agent's order never places a candidate ahead of one with a higher priority.
- **FR-QUEUEPRIO-012**: Candidates of no request come after every candidate of a request, and are neither gated nor held by priority.
- **FR-QUEUEPRIO-013**: With `FACTORY_QUEUE_BY_REQUEST=off`, FR-QUEUEPRIO-001 to 007, 011 and 012 still apply, and no use case is held by a request in focus.
- **FR-QUEUEPRIO-014**: A label change on a request or use case takes effect at the next supervisor pass, and never stops, comments on or relabels an issue already in the factory.
- **FR-QUEUEPRIO-015**: The summary's queue line shows each candidate of a request with its request's priority as `(must)`, `(should)` or `(could)` after its number.
- **FR-QUEUEPRIO-016**: `factory supervise --dry-run` prints the queue line with priorities and every `not launched` line with its reason, and launches, labels and comments nothing.
- **FR-QUEUEPRIO-017**: The supervisor no longer reads `priority:high` or `priority:low` as a priority, and its launch comment never quotes them.
- **FR-QUEUEPRIO-018**: `core/docs/WORKFLOW.md` (supervisor section) and `docs/OPERATING.md` describe the four priority labels, that priority is set only on requests, the queue order, the request in focus, `wont`, conflicting labels, `factory-hold` for one use case and the summary reasons; `core/` (code and documentation), `docs/OPERATING.md`, `README.md`, `skills/` and `templates/` no longer mention `priority:high` or `priority:low`; `CHANGELOG.md` has an entry for the change.
- **FR-QUEUEPRIO-019**: `docs/OPERATING.md` (the owner's page, "Giving it work") states, consistently with the supervisor section of `core/docs/WORKFLOW.md`: the four labels `priority:must`, `priority:should`, `priority:could` and `priority:wont`; that priority is set only on requests and their use cases inherit it; that a request without `priority:must`, `priority:should` or `priority:could` has none of its use cases launched; the queue order (must, then should, then could, then the place in the request's sub-issue list); the request in focus and that it keeps the focus while it has an issue in the factory; that `priority:wont` keeps the request open and launches nothing; that two or more priority labels launch nothing; that `factory-hold` sets one use case aside while the rest of its request goes on; and the summary reasons `no priority`, `priority won't`, `conflicting priority labels` and `priority only applies to requests`. It mentions neither `priority:high` nor `priority:low`, and the offline tests check both (the search for the old labels covers `docs/OPERATING.md`). (#133)

## Acceptance criteria

- Request #118 `priority:could` and request #119 `priority:must`, both with ready use cases and nothing in the factory → #119 is in focus; its first use case in sub-issue order is launched; the queue line shows it with `(must)`; #118's use cases are listed with `request #119 comes first`.
- Request #121 `priority:wont` → none of its use cases is launched, each is listed `priority won't`, #121 stays open with its labels. Relabelled `priority:should` → at the next pass its use cases are candidates.
- Request #118 `priority:should` with ten use cases, one ("FDN docs") labelled `factory-hold` → the other nine are launched one after another in sub-issue order; "FDN docs" is listed `label factory-hold`.
- Request #118 has a use case in the factory, then #119 gets `priority:must` → #118 stays in focus until none of its issues is in the factory; then #119 takes the focus.
- A request with `priority:must` and `priority:could` → none of its use cases is launched; each is listed `conflicting priority labels`.
- A request with no priority label → none of its use cases is launched; each is listed `no priority`.
- A use case labelled `priority:must` in a request labelled `priority:could` → it is ordered as `could`, and the summary lists it with `priority only applies to requests`.
- A loose issue labelled `priority:high` → it stays a candidate after every use case of the request in focus, and the summary lists it with `priority only applies to requests`.
- `factory supervise --dry-run` with the two requests of the first example → the summary shows the order with each candidate's priority and every exclusion with its reason; no label or comment is added.
- An owner reads only `docs/OPERATING.md` → they learn to label each request with one of `priority:must`, `priority:should`, `priority:could` or `priority:wont`, that an unlabelled request launches nothing, how the request in focus is chosen, how to set one use case aside with `factory-hold`, and what each summary reason means; a search of the page for `priority:high` or `priority:low` finds nothing.
