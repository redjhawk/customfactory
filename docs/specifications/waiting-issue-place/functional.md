# An issue that waits for another issue frees its place

## Purpose

An issue in the factory stopped with `waiting-issue` or `base-bug` counts today as in development while the issue it waits for is open, although no run of it is in progress and none can start. With `FACTORY_MAX_ACTIVE=1` (the default) one such issue stops every launch, and in a real project two of them stopped the queue for good. After this change such an issue leaves its place to work that can go on, and resumes by itself when its wait has ended and a place is free, before new work. First use case of #271 (issue #274).

## Actors

- **Owner**: sets `FACTORY_MAX_ACTIVE`, reads the supervisor's summary or runs `factory supervise --dry-run`, may start a run by hand.
- **Supervisor**: on each pass, decides for every issue in the factory what to do, counts the issues in development, resumes and launches within the places, and writes its summary.

## Definitions

- **Place in development**: one of the `FACTORY_MAX_ACTIVE` slots; an issue that holds one counts in `queue: X of Y in development`. A free place is a slot no issue holds, and none is free while an issue waits for the usage limit (as today).
- **Issue that waits for an issue**: an issue in the factory whose last stop is `waiting-issue` or `base-bug`, with no owner comment after it, while the issue it waits for is not known to be closed (open, or its state unreadable).
- **Issue whose wait has ended**: an issue in the factory whose last stop is `waiting-issue` or `base-bug`, with no owner comment after it, once the issue it waits for is closed.

## Scope

- Whether an issue that waits for an issue counts in development, its summary line, and the queue line.
- When and in what order the supervisor resumes the issues whose wait has ended, against the free places, the update retries (FR-UPDRETRY) and new issues.
- `FACTORY_MAX_ACTIVE=0`.
- `factory supervise --dry-run`.
- The documentation named below, the header comment of the supervisor and a changelog fragment.

## Exclusions

- Launching first the issue that others wait for, passing the focus on when a wait cannot end without the owner, and listing the new issues held for lack of a place: sibling use cases of #271.
- Changing the default of `FACTORY_MAX_ACTIVE`.
- The other relaunches (usage limit, retry after an error or a crash, repair, owner comment): they keep their place as today.
- The request in focus and which issues wait for a person (FR-FOCUSWAIT): unchanged.
- How a resumed issue's run goes on, and the relaunch and repair limits: unchanged.

## Behaviour

### Waiting takes no place

- An issue that waits for an issue takes no place in development, whatever the issue it waits for waits for in turn (a chain of waits takes no place either). Its summary line shows it `free` and still says `waiting for #N`, and it is not counted in `queue: X of Y in development`.
- The places it leaves go to the work that can go on: a ready issue of the queue is launched when a place is free, as for any free place.
- A base bug that every issue in the factory waits for, and that was never launched, is launched like any ready candidate when a place is free (it goes first in the queue as today).

### Resuming when the wait has ended

- An issue whose wait has ended is resumed only into a free place: resuming such issues never brings the number of issues in development above `FACTORY_MAX_ACTIVE` when it is 1 or more. Once resumed, it holds a place like any running issue.
- Order of the free places in a pass: first the issues whose wait has ended, then the update retries, then new issues. While an issue whose wait has ended has no place, no update retry and no new issue starts in that pass.
- Among the issues whose wait has ended: the priority of their request (must, then should, then could), then those whose request has none of these priorities or that belong to no request; within each, the lowest issue number first. The request in focus does not hold them back.
- An issue whose wait has ended and that gets no place in this pass is not resumed and gets no comment; it keeps its stop and its stage label, shows `free`, and its summary line says it waits for a place and names the closed issue it waited for. A later pass with a free place resumes it, in the order above.
- A resumed issue that stops again to wait for an issue gives its place back (it is again an issue that waits for an issue).

### `FACTORY_MAX_ACTIVE=0`

- Every issue whose wait has ended is resumed in the pass, with no limit on how many, and no new issue and no update retry is launched, as today.

### Unchanged

- Every other relaunch (usage limit, retry after an error or a crash, repair, owner comment) keeps its place as today.
- A run started by hand (a dispatch by the owner or `factory run <n>`) ignores the places, as today.
- An issue stopped for the owner takes no place, as today.

### Dry run

- `factory supervise --dry-run` prints the same decisions, summary lines and queue line as a real pass, and launches, resumes, labels and comments nothing.

## Failure flows

- The state of the issue waited for cannot be read: the issue is treated as waiting for an issue (it takes no place and is not resumed), as today for its resumption.

## Requirements

- **FR-WAITPLACE-001**: An issue in the factory whose last stop is `waiting-issue` or `base-bug`, with no owner comment after it, takes no place in development while the issue it waits for is not closed, whatever that issue waits for in turn.
- **FR-WAITPLACE-002**: The summary line of such an issue shows it `free` and says `waiting for #N` with the issue it waits for, and the queue line `queue: X of Y in development` does not count it.
- **FR-WAITPLACE-003**: The places such issues leave are free for the queue: with `FACTORY_MAX_ACTIVE=1`, an issue waiting for an open issue and nothing else running, a ready candidate is launched, and before that launch the queue line reads `queue: 0 of 1 in development`.
- **FR-WAITPLACE-004**: With `FACTORY_MAX_ACTIVE` 1 or more, the supervisor resumes an issue whose wait has ended only into a free place; resuming these issues never brings the number of issues in development above `FACTORY_MAX_ACTIVE`. A resumed issue counts in development.
- **FR-WAITPLACE-005**: In a pass, the issues whose wait has ended take the free places before the update retries, and the update retries before new issues; while an issue whose wait has ended has no place, no update retry and no new issue starts in that pass.
- **FR-WAITPLACE-006**: Issues whose wait has ended take the places by the priority of their request (must, then should, then could, then no such priority or no request), then the lowest issue number; the request in focus does not hold them back.
- **FR-WAITPLACE-007**: An issue whose wait has ended left without a place in a pass is not resumed and gets no comment in that pass, keeps its stop and its stage label, shows `free`, and its summary line says it waits for a place and names the closed issue it waited for.
- **FR-WAITPLACE-008**: Such an issue is resumed by a later pass that has a free place for it under FR-WAITPLACE-005 and FR-WAITPLACE-006.
- **FR-WAITPLACE-009**: With `FACTORY_MAX_ACTIVE=0`, every issue whose wait has ended is resumed in the pass, with no limit on how many, and nothing new (no new issue, no update retry) is launched.
- **FR-WAITPLACE-010**: An issue resumed after its wait ended that stops again with `waiting-issue` or `base-bug` takes no place under FR-WAITPLACE-001 from that stop on.
- **FR-WAITPLACE-011**: Relaunches after a usage limit, a retry after an error or a crash, a repair and an owner comment keep their place as before this change, and a run started by hand ignores the places.
- **FR-WAITPLACE-012**: `factory supervise --dry-run` prints the same decisions, summary lines and queue line as a real pass for these issues, and launches, resumes, labels and comments nothing.
- **FR-WAITPLACE-013**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, says that an issue that waits for another issue (or a base bug) takes no place; that it resumes when that issue is closed and a place is free, before update retries and new issues, by request priority then lowest number; and that with `FACTORY_MAX_ACTIVE=0` every such issue is still resumed and nothing new starts.
- **FR-WAITPLACE-014**: `docs/OPERATING.md` says, in the `waiting-issue` and `base-bug` rows and in the `FACTORY_MAX_ACTIVE` text, that a waiting issue takes no place and resumes when a place is free, and that `0` still resumes it.
- **FR-WAITPLACE-015**: `docs/OPERATING.md`, section *Giving it work*, no longer has the entry "When the queue locks itself".
- **FR-WAITPLACE-016**: `docs/GITHUB.md`, in the `FACTORY_MAX_ACTIVE` row, says that issues that wait for another issue do not count.
- **FR-WAITPLACE-017**: The header comment of `core/bin/supervisor.mjs` that defines "in development" says that an issue that waits for another issue holds no place.
- **FR-WAITPLACE-018**: A `changelog.d/` fragment says: "An issue that waits for another issue, or for a base bug, no longer takes a place in development, so it cannot stop the queue. It resumes when that issue closes and a place is free, before new work; with `FACTORY_MAX_ACTIVE=0` it still resumes."

## Acceptance criteria

- `FACTORY_MAX_ACTIVE=1`, #20 waits for open #10, nothing is running, #30 is ready with nothing holding it → #30 is launched; before the launch the summary counts `0 of 1 in development`, and #20's line shows `free` and `waiting for #10`.
- `FACTORY_MAX_ACTIVE=2`, #21 waits for #20 and #20 waits for open #10 → neither takes a place.
- `FACTORY_MAX_ACTIVE=1`, #20 (request `should`) and #21 (request `must`) waited for #10, now closed, nothing running → #21 is resumed; #20 is listed as waiting for a place and gets no comment; no new issue is launched.
- `FACTORY_MAX_ACTIVE=1`, #10 is closed, #20 waited for it, #30 is running → #20 is listed as waiting for a place; in the pass after #30 ends, #20 is resumed before any new issue.
- One free place, #20 whose wait has ended and #25 due an update retry → #20 takes the place; #25 is listed as waiting for a place and is tried in a later pass.
- `FACTORY_MAX_ACTIVE=0`, #20 and #21 waited for #10, now closed → both are resumed; no new issue is launched.
- Every issue in the factory waits for base bug #40, never launched, one place → #40 is launched.
- #20 is resumed after #10 closed and stops again waiting for #11 → from then on #20 shows `free` and is not counted.
- `factory supervise --dry-run` in any of these situations → prints the same lines and changes nothing on GitHub.
