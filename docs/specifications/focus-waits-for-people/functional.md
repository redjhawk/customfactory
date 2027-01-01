# The focus moves on while the request in focus only waits for people

## Purpose

Today the request in focus keeps the focus until it has no issue left in the factory, even when every one of those issues is stopped for the owner. Its place in development is free, but every other request's use cases show `request #N comes first`, so the queue stands still until the owner answers; `FACTORY_QUEUE_BY_REQUEST=off` is the only way out and drops the focus also while the request progresses. The owner wants the factory to stay busy while they take time to answer: when the request in focus only waits for people, the supervisor launches the next request's work, and the first request takes the focus back once it has work again. Use case of #211 (issue #212). It refines the request in focus of [Supervisor queue priority](../supervisor-queue-priority/functional.md) (FR-QUEUEPRIO-008, 009).

## Actors

- **Owner**: answers or resumes the issues that wait for them, reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, chooses the request in focus, launches the next candidates and writes its summary.

## Definitions

- **Issue that waits for a person**: an issue in the factory whose last stop is one the supervisor does not resume without the owner: questions, needs-human, given up, a one-way door, sensitive files, a run cancelled by hand, a last run that ended with no stop, no run that anyone trusted started, and the other stops the supervisor reports as waiting for the owner. An issue in the factory that waits for another issue (`waiting for #N`) waits for a person when #N waits for a person, or when its wait cannot end without the owner ([Focus owner waits](../focus-owner-waits/functional.md), FR-OWNERWAIT-001, 002).
- **Issue that goes on without the owner**: an issue in the factory that does not wait for a person: a run is queued or running, or the factory relaunches it on its own (usage limit, retry after a crash, repair, owner comment whose run should start, a base bug it waits for that does not wait for a person).
- **Request that waits for people**: a request with at least one issue in the factory, every one of which waits for a person, and no candidate use case (a ready use case: it passes the priority gate, `factory-hold` and its blockers). Its technical tasks count as its issues, as today.
- The other terms (request, request in focus, issue in the factory, candidate, summary) are those of the glossary and of FR-QUEUEPRIO.

## Scope

- Which request is in focus when one or more requests wait for people, and the summary line that says so, including `factory supervise --dry-run`.
- `core/docs/WORKFLOW.md` (*One request at a time*), the header comment of the supervisor that describes the focus, and a changelog fragment.

## Exclusions

- Running more than `FACTORY_MAX_ACTIVE` issues at a time.
- Changing priorities, the priority gate, the blockers, `factory-hold`, the base-bug rules or the order inside a request.
- Stopping, relabelling or commenting on any issue because the focus moved.
- `FACTORY_QUEUE_BY_REQUEST=off`: unchanged, no request in focus.

## Behaviour

- A request with a candidate use case, or with an issue that goes on without the owner, is treated as today: when it has an issue in the factory it keeps the focus against requests without one.
- A request that waits for people does not hold the focus: the request in focus is chosen among the other requests with the existing focus order (requests with an issue in the factory first, then highest priority, then an owner request before an AI request, then the lowest number), and that request's first candidate in queue order is launched.
- A request that waited for people takes part in the focus choice again as soon as it has a candidate or an issue that goes on without the owner (for example, the owner answered and the issue was resumed). It takes the focus back only when it ranks first by the existing focus order; at the same rank the lowest number wins, as today. Nothing is remembered between passes: having waited gives a request no precedence. The request launched meanwhile keeps its issues already in the factory; nothing running is stopped.
- An issue that waits for a person never counts toward `FACTORY_MAX_ACTIVE`, as today.
- The summary: for every request that waits for people, when the queue lines are shown, one line `request #A waits for the owner (#X, #Y, ...); next: request #B`, listing every open issue of request #A in the factory once, highest number first, and #B the request in focus of the pass. When no request takes the focus, the line ends with `next: none`.
- The use cases of other requests held by the request in focus keep the reason `request #N comes first`, naming the request actually in focus.

## Failure flows

- When the state of an issue in the factory cannot be read in a pass, it counts as an issue that goes on without the owner: its request keeps the focus as today, and nothing new is launched for another request because of it.

## Requirements

- **FR-FOCUSWAIT-001**: When the request that would be in focus by FR-QUEUEPRIO-008 waits for people (every one of its issues in the factory waits for a person and it has no candidate use case), it is not in focus, and the request in focus is chosen among the other requests by FR-QUEUEPRIO-008 and 009; the first candidate of that request in queue order is launched when a place is free.
- **FR-FOCUSWAIT-002**: An issue in the factory that waits for another issue counts as waiting for a person exactly when that other issue waits for a person; otherwise it goes on without the owner.
- **FR-FOCUSWAIT-003**: A request with a candidate use case, or with an issue in the factory that goes on without the owner (running, queued, or waiting for a usage-limit relaunch, a crash retry, a repair or a base bug that does not wait for a person), keeps the focus as FR-QUEUEPRIO-008 says; the use cases of other requests are listed `request #N comes first`.
- **FR-FOCUSWAIT-004**: A request that waited for people takes part in the choice of the request in focus again at the first pass where it has a candidate or an issue that goes on without the owner; when it ranks first by the focus order of FR-QUEUEPRIO-008 (priority, then an owner request before an AI request, then the lowest number), its candidate is launched before any candidate of the request launched meanwhile; otherwise the request that ranks first keeps the focus. The choice depends only on the state of the pass: having waited gives a request no precedence.
- **FR-FOCUSWAIT-005**: When the queue lines are shown, the summary has, for each request that waits for people, one line `request #A waits for the owner (#X, #Y, ...); next: request #B`, listing each open issue of #A in the factory once, highest number first, with #B the request in focus of the pass, or `next: none` when there is none. `factory supervise --dry-run` prints it and launches, labels and comments nothing.
- **FR-FOCUSWAIT-006**: An issue that waits for a person never counts toward `FACTORY_MAX_ACTIVE`; the number of issues in development never exceeds it.
- **FR-FOCUSWAIT-007**: With `FACTORY_QUEUE_BY_REQUEST=off`, there is no request in focus and no `waits for the owner` line; the order is by priority as today.
- **FR-FOCUSWAIT-008**: Moving the focus never stops, relabels or comments on an issue already in the factory.
- **FR-FOCUSWAIT-009**: `core/docs/WORKFLOW.md`, *One request at a time*, says that the focus passes to the next request while every open issue of the request in focus waits for a person, and comes back as soon as it has work again, and shows the `request #118 waits for the owner (#196, #193, #134); next: request #122` summary line; the header comment of `core/bin/supervisor.mjs` that describes the focus says the same; a `changelog.d/` fragment reads: "The queue no longer stands still while the request in focus only waits for the owner: the supervisor launches the next request's work, and the first request takes the focus back once it has work again."

## Acceptance criteria

- Request #118 (must) has #196 with questions and #193 and #134 given up, and no candidate; request #122 (must) has ready #145 → #145 is launched; the summary has `request #118 waits for the owner (#196, #193, #134); next: request #122`.
- Same, but #118 also has ready #150 → #150 is launched; #145 is listed `request #118 comes first`; no `waits for the owner` line.
- #145 of #122 is running; the owner answers #196 and it is resumed → #196 runs; at the next free place #118's ready use case is launched before #122's next one.
- Request #118 (could) waited for people while #145 of request #122 (must) ran; the owner answers #196 and it is resumed → at the next free place #122's next candidate is launched; #118's ready use case is listed `request #122 comes first`.
- Request #130 (must) waited for people while #145 of request #122 (must) ran; #130 then has a ready use case → at the next free place #122's next candidate is launched (lowest number at the same rank).
- Request #118 has only #129 running → #145 stays held (`request #118 comes first`).
- Request #118 has only #160 waiting for base bug #170, and #170 is running → #118 keeps the focus; #145 stays held.
- Request #118 has only #160 waiting for base bug #170, and #170 gave up → #118 waits for people; #145 is launched.
- Request #118 waits for people and no other request has a candidate → nothing of a request is launched; the summary has `request #118 waits for the owner (...); next: none`.
- `FACTORY_QUEUE_BY_REQUEST=off` → order by priority only, as today; no `waits for the owner` line.
- `FACTORY_MAX_ACTIVE=1`, #118 waits for people and #145 of #122 is running → nothing else is launched (#118's issues do not count, #145 does).
