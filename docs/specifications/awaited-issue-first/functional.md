# The issue that stopped issues wait for is launched first

## Purpose

Since FR-WAITPLACE, an issue that waits for an issue takes no place, but the free place can still go to unrelated work while the issue it waits for was never launched, for example because that issue belongs to another request than the request in focus, or has a lower priority. The owner's stopped work must be unlocked as early as possible: the supervisor launches the issue that stopped issues wait for before unrelated work, without anyone dispatching it by hand, and never against the owner's controls. Second use case of #271 (issue #275).

## Actors

- **Owner**: labels requests with their priority, holds an issue with `factory-hold`, sets `FACTORY_MAX_ACTIVE` and `FACTORY_QUEUE_BY_REQUEST`, reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, finds the awaited issues, orders the free places, launches, and writes its summary and launch comments.

## Definitions

- **Stopped waiting issue**: an issue in the factory whose last stop is `waiting-issue` or `base-bug`, with no owner comment after it, while the issue it waits for is not closed (an issue that waits for an issue, FR-WAITPLACE).
- **Split issue**: an open issue that is not launched itself because it was split into sub-issues; it closes once its sub-issues are merged.
- **Awaited issue**: an open issue that was never in the factory and is reached from a stopped waiting issue by following, any number of times:
  - from a stopped waiting issue to the issue it waits for;
  - from an issue in the factory that is itself a stopped waiting issue to the issue it waits for (a chain);
  - from a split issue to each of its open sub-issues;
  - from an awaited issue to each open issue it depends on (its "Blocked by" or "Depends on" section).
- **Issues waiting for an awaited issue**: the stopped waiting issues from which it is reached.

## Scope

- Which issues are awaited issues, which of them are launched, and their order against the other work of a pass.
- Their `not launched` lines, the queue line, and the launch comment of an awaited issue.
- How a launched awaited issue counts when the supervisor chooses the request in focus.
- `FACTORY_QUEUE_BY_REQUEST=off`, `FACTORY_MAX_ACTIVE=0`, `factory supervise --dry-run`.
- The documentation named below, the header comment of the supervisor and a changelog fragment.

## Exclusions

- Moving an issue ahead because of a dependency between issues never launched that no stopped waiting issue leads to.
- Launching an issue against the owner's hold or priority.
- What happens to the focus while an awaited issue is held, and showing awaited issues when no place is free: sibling use cases of #271.
- The resumption of issues whose wait has ended, update retries and base bugs: unchanged (FR-WAITPLACE, FR-UPDRETRY, FR-AIREQ).

## Behaviour

### Which issues move ahead

- Only stopped waiting issues move another issue ahead. A dependency named by an issue never launched moves nothing ahead, unless that issue is itself an awaited issue.
- Every issue reached by the definition above that was never in the factory is an awaited issue, at any depth of the chain. An issue already in the factory, a closed issue, and a split issue itself are passed through or stop the walk; they are never launched as awaited issues.

### What still holds an awaited issue back

- An awaited issue is not launched when any of these holds, and keeps the `not launched` reason it has today: it carries `factory-hold` or another excluding label; its request has no priority, `priority:wont` or conflicting priority labels; it depends on an open issue (`blocked by #N`); its author is not trusted.
- Its `not launched` line then also names the issues waiting for it, for example `#242	not launched	label factory-hold; #228, #229 wait for it`, lowest number first. Nothing changes on GitHub for it.
- An awaited issue that depends on an open issue stays `blocked by #N`, and that open issue is an awaited issue too when it was never in the factory.

### What no longer holds it back

- The request in focus does not hold an awaited issue back: it is never given the reason `request #N comes first`.
- A higher priority does not hold it back: it goes before candidates whose request has a higher priority.

### Order of the free places

- In a pass, the free places go in this order: issues whose wait has ended, update retries, base bugs, awaited issues, the rest of the queue.
- Among awaited issues: the priority of their request (must, should, could, then no such priority or no request), then the lowest issue number.
- The queue line lists the awaited issues in that place of the order, each with its request's priority as for any candidate.
- The same order holds with `FACTORY_QUEUE_BY_REQUEST=off`.
- With `FACTORY_MAX_ACTIVE=0` no awaited issue is launched, as no new issue is.

### After the launch

- The launch comment of an awaited issue names the issues waiting for it.
- A launched awaited issue holds a place like any launched issue.
- When the supervisor chooses the request in focus, an issue in the factory that stopped waiting issues wait for does not count for its own request: its launch does not by itself move its request into focus ahead of the request that has the focus under FR-QUEUEPRIO-008 and FR-QUEUEPRIO-009.
- Once the awaited issue is merged and closed, the issues that waited for it are issues whose wait has ended and resume under FR-WAITPLACE.

### Dry run

- `factory supervise --dry-run` prints the same queue line, `not launched` lines and decisions as a real pass, and launches, labels and comments nothing.

## Failure flows

- The sub-issues or the state of an issue on the walk cannot be read: the walk does not go on through that issue; nothing reached only through it is an awaited issue in that pass, and the rest of the pass goes on as before.

## Requirements

- **FR-AWAITED-001**: An open issue never in the factory is an awaited issue when it is reached from a stopped waiting issue by following the issue it waits for, through further stopped waiting issues, from a split issue to its open sub-issues, and from an awaited issue to the open issues it depends on, at any depth.
- **FR-AWAITED-002**: Only stopped waiting issues (`waiting-issue` or `base-bug`) make an issue awaited: an open issue that only issues never launched depend on keeps its ordinary place in the queue.
- **FR-AWAITED-003**: An awaited issue is never held back by the request in focus and is never listed with the reason `request #N comes first`.
- **FR-AWAITED-004**: An awaited issue is launched before candidates whose request has a higher priority than its own.
- **FR-AWAITED-005**: An awaited issue is not launched when it carries `factory-hold` or another excluding label, when its request has no priority, `priority:wont` or conflicting priority labels, when it depends on an open issue, or when its author is not trusted; it keeps the `not launched` reason it has today, and nothing on GitHub changes for it.
- **FR-AWAITED-006**: The `not launched` line of a held awaited issue gives its reason followed by the issues waiting for it, lowest number first, in the form `<reason>; #A, #B wait for it`.
- **FR-AWAITED-007**: In a pass the free places go, in this order, to issues whose wait has ended, update retries, base bugs, awaited issues, then the rest of the queue.
- **FR-AWAITED-008**: Awaited issues take the places by the priority of their request (must, then should, then could, then no such priority or no request), then the lowest issue number.
- **FR-AWAITED-009**: The queue line lists the awaited issues in the place of FR-AWAITED-007 and FR-AWAITED-008, each with its request's priority as for any candidate.
- **FR-AWAITED-010**: With `FACTORY_QUEUE_BY_REQUEST=off`, FR-AWAITED-001 to 009 still apply.
- **FR-AWAITED-011**: With `FACTORY_MAX_ACTIVE=0`, no awaited issue is launched.
- **FR-AWAITED-012**: The launch comment of an awaited issue names the issues waiting for it.
- **FR-AWAITED-013**: When the supervisor chooses the request in focus, an issue in the factory that stopped waiting issues wait for does not count for its own request; with #140 in focus and #242 of another request launched as an awaited issue, #140 keeps the focus while it has an issue in the factory.
- **FR-AWAITED-014**: When the sub-issues or the state of an issue on the walk cannot be read, nothing reached only through it is an awaited issue in that pass, and the pass goes on.
- **FR-AWAITED-015**: `factory supervise --dry-run` prints the same queue line, `not launched` lines and decisions as a real pass for awaited issues, and launches, labels and comments nothing.
- **FR-AWAITED-016**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, gives the order of the free places (FR-AWAITED-007), says what an awaited issue is, how chains, split issues and the dependencies of an awaited issue are followed, and what still holds one back (FR-AWAITED-005).
- **FR-AWAITED-017**: `docs/OPERATING.md`, section *Giving it work*, says that an issue that stopped issues wait for goes ahead of other work, also of another request or a lower priority, except when the owner holds it (`factory-hold`, its request's priority).
- **FR-AWAITED-018**: The header comment of `core/bin/supervisor.mjs` that describes the queue order gives the order of FR-AWAITED-007 and names awaited issues.
- **FR-AWAITED-019**: A `changelog.d/` fragment says: "The supervisor launches first the issue that stopped issues wait for, following chains and the sub-issues of a split issue, also when it belongs to a request that is not in focus."

## Acceptance criteria

The issue numbers are illustrative.

- One free place; #229 waits for #228, #228 for #151, a split issue whose only open sub-issue #242 was never launched; request #140 of #228 and #229 is in focus and has ready #230 → #242 is launched, its launch comment names #228 and #229, and #230 waits for a later place.
- The same, with #242's request `priority:could` and #140 `priority:must` → #242 is still launched first.
- The same, with #242 labelled `factory-hold` → #242 is not launched; its line reads `label factory-hold; #228, #229 wait for it`; nothing changes on GitHub.
- #20 is stopped waiting for #10, which depends on open #9, never launched → #10 stays `blocked by #9` and is not launched; #9 is an awaited issue and is launched first.
- #31, never launched, depends on #30, and no stopped issue leads to #30 → #30 keeps its ordinary place in the queue.
- Base bug #40 and awaited issue #242 are both ready with one free place → #40 is launched first.
- Two awaited issues, #50 of a `should` request and #60 of a `must` request, one free place → #60 is launched.
- `FACTORY_QUEUE_BY_REQUEST=off`, the first example → #242 is launched before #230.
- `FACTORY_MAX_ACTIVE=0`, the first example → #242 is not launched.
- #242 is running after its launch; request #140 still has #228 and #229 in the factory → #140 keeps the focus.
- `factory supervise --dry-run` in the first example → the queue line shows #242 before #230, and nothing changes on GitHub.
