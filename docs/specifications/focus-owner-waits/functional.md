# The focus moves on when a wait cannot end without the owner

## Purpose

Since FR-FOCUSWAIT, the focus passes to the next request when every issue in the factory of the request in focus waits for a person and the request has no candidate. But an issue stopped waiting for an issue that was never launched and that the owner holds back, or for issues that wait for each other, counts today as going on without the owner: its request keeps the focus and holds every other request, although nothing can move until the owner acts. The owner wants the factory to stay busy and to learn which decision is missing. Third use case of #271 (issue #276). It refines FR-FOCUSWAIT-002 and 003, and reuses the walk of [Awaited issue first](../awaited-issue-first/functional.md) (FR-AWAITED-001).

## Actors

- **Owner**: holds or releases issues (`factory-hold`, a request's priority), reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, decides which waits cannot end without the owner, chooses the request in focus and writes its summary.

## Definitions

- **Stopped waiting issue**, **split issue**, **awaited issue**: as in FR-AWAITED.
- **Held issue**: an open issue never in the factory that carries `factory-hold` or another excluding label, whose request has no priority, `priority:wont` or conflicting priority labels, or whose author is not trusted. Its **cause** is the `not launched` reason the supervisor gives it today: `label factory-hold`, `label <name>`, `no priority`, `priority won't`, `conflicting priority labels`, `author not trusted`.
- **Wait that cannot end without the owner**: the wait of a stopped waiting issue when, following the issue it waits for through further stopped waiting issues, the open sub-issues of split issues and the open dependencies of issues never launched:
  - every path ends at a held issue or comes back to an issue already on that path (a circular wait, including an issue that waits for itself), and
  - no path reaches an issue that goes on: an issue running or queued, one the factory relaunches or resumes on its own, an issue never launched that is not held and has no open dependency, or an issue whose state cannot be read.
  A split issue with several open sub-issues counts as soon as one of them leads to a held issue or a circular wait. An issue never launched with open dependencies counts when one of its dependencies does and none goes on.
- **Issue that waits for a person** (FR-FOCUSWAIT) now also covers a stopped waiting issue whose wait cannot end without the owner.

## Scope

- Which waits count as waiting for a person when the supervisor chooses the request in focus.
- The summary lines that name the cause of each such wait, including `factory supervise --dry-run` and `FACTORY_QUEUE_BY_REQUEST=off`.
- `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GLOSSARY.md`, the header comment of `core/bin/supervisor.mjs` and a changelog fragment.

## Exclusions

- Commenting on or labelling any issue to tell the owner.
- Breaking a circular wait automatically.
- Stopping anything running.
- Changing which issues are awaited issues, their order or their `not launched` lines (FR-AWAITED).
- `FACTORY_QUEUE_BY_REQUEST=off`: still no request in focus.

## Behaviour

- A request whose every issue in the factory either waits for a person as today or is in a wait that cannot end without the owner, and which has no candidate, is a request that waits for people: the focus passes to the next request by FR-FOCUSWAIT-001, and its `request #A waits for the owner (...); next: ...` line lists these issues too.
- A request with a candidate, or with one issue in the factory that goes on without the owner, keeps the focus as today (FR-FOCUSWAIT-003).
- A wait for an issue that is running, queued, will be resumed by the factory, or can be launched (never launched, not held, no open dependency) goes on without the owner, even when no place is free.
- The summary, whenever the queue lines are shown, with or without a request in focus, names the cause of each wait that cannot end without the owner:
  - for a held issue reached: one line `#W waits for #H: <cause>` per stopped waiting issue #W and held issue #H it reaches, #W lowest first, then #H lowest first; for example `#228 waits for #242: label factory-hold`;
  - for a circular wait: one line `#A, #B wait for each other` listing the issues of the cycle once, lowest first (`#A waits for itself` when the cycle is one issue); a stopped waiting issue outside the cycle whose wait reaches it has the line `#W waits for #A, #B, which wait for each other`.
- Once the owner removes the cause (the label, a priority, breaking the cycle), at the next pass the wait goes on: its line is gone, the request takes part in the choice of the focus again by today's rules, and having waited gives it no precedence; an awaited issue no longer held is launched by FR-AWAITED.
- Nothing is commented, labelled or stopped because of these waits.

## Failure flows

- The state, sub-issues or dependencies of an issue on the walk cannot be read: that path counts as one that goes on, so the wait goes on without the owner; no cause line is written for it, and the rest of the pass goes on.

## Requirements

- **FR-OWNERWAIT-001**: A stopped waiting issue whose wait, followed through further stopped waiting issues, the open sub-issues of split issues and the open dependencies of issues never launched, only ends at held issues (`factory-hold` or another excluding label, request with no priority, `priority:wont` or conflicting priority labels, author not trusted) or comes back to an issue already on its path, counts as an issue that waits for a person when the supervisor chooses the request in focus.
- **FR-OWNERWAIT-002**: An issue that waits for itself, or issues that wait for each other, directly or through a chain, each count as waiting for a person.
- **FR-OWNERWAIT-003**: A wait that reaches any issue that goes on (running or queued, relaunched or resumed by the factory, never launched with no hold and no open dependency) goes on without the owner, also when another path of it ends at a held issue, and also when no place is free.
- **FR-OWNERWAIT-004**: A split issue with several open sub-issues leads to a wait that cannot end without the owner when one of its sub-issues does and none goes on; an issue never launched with open dependencies, likewise for its dependencies.
- **FR-OWNERWAIT-005**: When every issue in the factory of the request that would be in focus waits for a person (FR-FOCUSWAIT-002 or FR-OWNERWAIT-001, 002) and the request has no candidate, the focus passes on by FR-FOCUSWAIT-001, and its `waits for the owner` line lists these issues by FR-FOCUSWAIT-005.
- **FR-OWNERWAIT-006**: When the queue lines are shown, the summary has, for each stopped waiting issue #W whose wait reaches a held issue #H, the line `#W waits for #H: <cause>`, with the cause the `not launched` reason of #H (`label factory-hold`, `label <name>`, `no priority`, `priority won't`, `conflicting priority labels`, `author not trusted`); lines ordered by #W then #H, lowest first.
- **FR-OWNERWAIT-007**: When the queue lines are shown, the summary has, for each circular wait, one line `#A, #B wait for each other` naming its issues once, lowest first, or `#A waits for itself`; and for each stopped waiting issue #W outside the cycle whose wait reaches it, `#W waits for #A, #B, which wait for each other`.
- **FR-OWNERWAIT-008**: The lines of FR-OWNERWAIT-006 and 007 are written also with `FACTORY_QUEUE_BY_REQUEST=off`, where there is still no request in focus and no `waits for the owner` line.
- **FR-OWNERWAIT-009**: When the state, sub-issues or dependencies of an issue on the walk cannot be read, that path goes on: the wait counts as going on without the owner and has no cause line.
- **FR-OWNERWAIT-010**: Once the cause is removed, at the next pass the wait goes on, its cause line is no longer written, and the request takes part in the focus choice by FR-FOCUSWAIT-004 with no precedence for having waited.
- **FR-OWNERWAIT-011**: These waits never add a comment or label and never stop anything running; `factory supervise --dry-run` prints the same lines and launches, labels and comments nothing.
- **FR-OWNERWAIT-012**: `core/docs/WORKFLOW.md`, *One request at a time*, says which waits count as waiting for the owner (held issue, circular wait) and shows the cause lines `#228 waits for #242: label factory-hold` and `#12, #15 wait for each other`; the header comment of `core/bin/supervisor.mjs` that describes the focus says the same.
- **FR-OWNERWAIT-013**: `docs/OPERATING.md` says what the owner does when the summary names a held issue (release it: remove the label or give its request a priority, or drop the waiting issue) or a circular wait (remove the wait on one of the issues).
- **FR-OWNERWAIT-014**: `docs/GLOSSARY.md`, **Issue that waits for a person**, includes the stopped waiting issue whose wait reaches only held issues or a circular wait.
- **FR-OWNERWAIT-015**: A `changelog.d/` fragment reads: "The queue no longer stands still when the request in focus only waits for an issue you hold back, or for issues that wait for each other: the focus passes to the next request and the summary names the cause."

## Acceptance criteria

The issue numbers are illustrative.

- Request #140 in focus has only #228, stopped waiting for #242 labelled `factory-hold`; request #150 has ready #155 → #155 is launched; the summary has `#228 waits for #242: label factory-hold` and `request #140 waits for the owner (#228); next: request #150`.
- The same, #242 not held but its request without priority → #155 is launched; `#228 waits for #242: no priority`.
- Request #140 has only #12 and #15, waiting for each other → the focus passes on; `#12, #15 wait for each other`.
- #228 waits for #242, which is running → #140 keeps the focus; no cause line.
- #228 waits for split #151 with open sub-issues #242 (held) and #243 (ready) → #140 keeps the focus.
- #228 waits for #242 held, and #140 also has ready #230 → #140 keeps the focus and #230 is launched.
- The sub-issues of #151 on #228's path cannot be read → #140 keeps the focus; no cause line.
- `FACTORY_QUEUE_BY_REQUEST=off`, the first example → order by priority as today, no `waits for the owner` line, and `#228 waits for #242: label factory-hold` is written.
- The owner removes `factory-hold` from #242 → at the next pass with a free place #242 is launched, and the cause line is gone.
