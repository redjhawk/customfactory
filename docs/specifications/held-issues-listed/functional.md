# The issues not launched are listed when no place is free

## Purpose

Today the supervisor considers new issues only when a place in development is free. With every place taken, or while it waits for a usage limit, its summary shows neither the issues that are ready nor those held for another reason, so the owner cannot tell why an issue, even the one stopped issues wait for, has not been launched. The summary must list, in every pass, each issue the queue considers that is not launched, with its reason. Third use case of #271 (issue #277); builds on FR-AWAITED.

## Actors

- **Owner**: reads the supervisor's summary or runs `factory supervise --dry-run`; sets `FACTORY_MAX_ACTIVE`.
- **Supervisor**: on each pass, decides the queue and writes its summary.

## Definitions

- **Ready issue**: an issue the queue would launch in this pass if there were a free place: it passes every rule of the queue (priority, `factory-hold` and other excluding labels, dependencies, request in focus, awaited issues: FR-QUEUEPRIO, FR-AWAITED) and is held back only by the lack of a free place or by the usage limit.
- **Issues the queue considers**: the issues that get a `not launched` line, or a place in the queue line, when a place is free (FR-QUEUEPRIO, FR-AWAITED). Issues the summary leaves out on purpose today (untrusted authors, requests) stay out.

## Scope

- The `not launched` lines and the queue line of a supervisor pass in which no place is free or the supervisor waits for a usage limit, including `factory supervise --dry-run` and `FACTORY_MAX_ACTIVE=0`.
- The documentation named below and a changelog fragment.

## Exclusions

- Changing the order of the queue or which issues are launched.
- Listing issues the summary leaves out on purpose today (untrusted authors, requests).
- Showing this information on the issues themselves (no comment, no label).
- The lines of issues whose wait has ended and of update retries waiting for a place: unchanged (FR-WAITPLACE, FR-UPDRETRY).

## Behaviour

### When no place is free or the usage limit is awaited

- Each issue the queue considers that is not launched has exactly one `not launched` line with one reason.
- An issue held for another reason shows the reason it shows when a place is free: `no priority`, `priority won't`, `conflicting priority labels`, `priority only applies to requests` where it applies today, `label factory-hold`, `blocked by #N`, `request #N comes first`, or any other reason the queue gives today.
- A ready issue shows `no free place` when no place is free, and `waiting for the usage limit` when the supervisor waits for a usage limit. When both apply, the reason is `waiting for the usage limit`.
- A `not launched` line of an awaited issue also names the stopped issues waiting for it, lowest number first, in the form of FR-AWAITED-006, for example `#242	not launched	no free place; #228, #229 wait for it`.
- The `not launched` lines go by issue number, the ready issues mixed with the others.
- The ranking agent is not called, and no probe is run to list the issues. The queue line shows the count and, when it applies, the usage limit (`queue: 2 of 2 in development`, `queue: 1 of 2 in development, waiting for the usage limit`), and no order.
- With `FACTORY_MAX_ACTIVE=0`, no place is ever free: ready issues say `no free place`.

### When a place is free

- Unchanged: the ready issues are launched into the free places or listed in the queue line's order; none of them gets a `no free place` line.

### Effects

- Listing the issues never launches, comments on or labels any of them.
- `factory supervise --dry-run` prints the same lines as a real pass, and launches, labels and comments nothing.

## Failure flows

- When the request, the dependencies or the awaited walk of an issue cannot be read, the issue gets the line it gets in the same case when a place is free.

## Requirements

- **FR-HELDLIST-001**: In a pass with no free place, each issue the queue considers that is not launched appears on exactly one `not launched` line with one reason.
- **FR-HELDLIST-002**: In a pass in which the supervisor waits for a usage limit, each issue the queue considers that is not launched appears on exactly one `not launched` line with one reason.
- **FR-HELDLIST-003**: An issue held for a reason other than the lack of a place or the usage limit shows, in a pass with no free place or during a usage limit, the same reason it shows in a pass with a free place (`no priority`, `priority won't`, `conflicting priority labels`, `label factory-hold`, `blocked by #N`, `request #N comes first`, and the other reasons of today).
- **FR-HELDLIST-004**: A ready issue's reason is `no free place` when no place is free and the supervisor does not wait for a usage limit.
- **FR-HELDLIST-005**: A ready issue's reason is `waiting for the usage limit` whenever the supervisor waits for a usage limit, whether or not a place is free.
- **FR-HELDLIST-006**: Only a ready issue gets `no free place` or `waiting for the usage limit` as its `not launched` reason.
- **FR-HELDLIST-007**: The `not launched` line of an awaited issue, ready or held, ends with `; #A, #B wait for it`, naming the stopped issues waiting for it, lowest number first; for example `#242	not launched	no free place; #228, #229 wait for it`.
- **FR-HELDLIST-008**: The `not launched` lines of a pass are ordered by issue number.
- **FR-HELDLIST-009**: In a pass that can launch no new issue (no free place or a usage limit awaited), the ranking agent is not called, no probe is run for the new issues, and the queue line shows no order: `queue: X of Y in development`, followed by `, waiting for the usage limit` when it applies.
- **FR-HELDLIST-010**: In a pass with a free place and no usage limit awaited, the ready issues are launched or listed in the queue line's order as before, and none of them has a `not launched` line with `no free place`.
- **FR-HELDLIST-011**: With `FACTORY_MAX_ACTIVE=0`, ready issues are listed with `no free place` (or `waiting for the usage limit` during a usage limit).
- **FR-HELDLIST-012**: Listing the issues never launches, comments on or labels any issue.
- **FR-HELDLIST-013**: `factory supervise --dry-run` prints the same queue line and `not launched` lines as a real pass in the same state, and launches, labels and comments nothing.
- **FR-HELDLIST-014**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, says that the issues not launched are listed with their reasons also when no place is free or during a usage limit, and gives the reasons `no free place` and `waiting for the usage limit`.
- **FR-HELDLIST-015**: `docs/OPERATING.md` explains, next to the other summary reasons, what `no free place`, `waiting for the usage limit` and `#A, #B wait for it` mean in the summary.
- **FR-HELDLIST-016**: A `changelog.d/` fragment says: "The supervisor's summary lists the issues that were not launched, each with its reason, also when no place is free or while it waits for a usage limit, and names the stopped issues that wait for them."

## Acceptance criteria

The issue numbers are illustrative.

- `FACTORY_MAX_ACTIVE=2`, two issues running, #242 ready and awaited by #228 and #229 → the queue line reads `queue: 2 of 2 in development` with no order, and #242's line reads `no free place; #228, #229 wait for it`.
- `FACTORY_MAX_ACTIVE=1`, one issue running, #30 ready in the request in focus, #31 of a request without a priority, #32 of another request with a priority → three lines in that order: #30 `no free place`, #31 `no priority`, #32 `request #N comes first` (N the request in focus).
- An issue waits for the usage limit and #30 is ready → #30's line reads `waiting for the usage limit`.
- Every place taken and five ready issues → no ranking agent runs; five `no free place` lines.
- One free place and two ready issues → one is launched, the other is in the queue line's order, and neither has a `no free place` line.
- `FACTORY_MAX_ACTIVE=0` and #30 ready → #30's line reads `no free place`.
- `factory supervise --dry-run` in the first example → the same lines; no issue is launched, labelled or commented.
