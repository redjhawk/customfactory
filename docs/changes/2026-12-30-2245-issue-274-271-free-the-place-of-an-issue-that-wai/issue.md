# Issue #274 [#271] Free the place of an issue that waits for another

Part of #271

**Outcome**
The owner's queue no longer locks itself: an issue that waits for another issue leaves its place in development to work that can go on, and resumes by itself when its wait ends.

**Situation**
Today an issue in the factory stopped with `waiting-issue` or `base-bug` counts as in development while the issue it waits for is open, although no run of it is in progress and none can start. With `FACTORY_MAX_ACTIVE=1` (the default) one waiting issue is enough to stop every launch; in redjhawk/atalaya two waiting issues took both places and nothing was launched after 2026-12-29. An issue stopped for the owner already takes no place. `FACTORY_MAX_ACTIVE=0` is documented as "let the work in progress finish without starting anything new" and today still resumes waiting issues. This is the first of four use cases of #271; which issue takes the freed place is the next one's subject. The issue numbers in the rules and examples are illustrative, not issues of this repository.

**Visible behavior**
- An issue in the factory waits for an open issue → the summary shows it as `free`, still with `waiting for #N`, and it is not counted in `queue: X of Y in development`.
- The issue it waits for closes and a place is free → the supervisor resumes the waiting issue, which then takes a place like any running issue.
- The issue it waits for closes and no place is free → the issue is not resumed or commented on in this pass, keeps its stop and its label, and the summary lists it as waiting for a place; a later pass with a free place resumes it.
- `factory supervise --dry-run` prints the same lines and launches, labels and comments nothing.

**Decision rules**
1. An issue in the factory stopped with `waiting-issue` or `base-bug` takes no place in development while the issue it waits for is open, whatever that issue waits for in turn.
2. Waiting issues whose wait has ended take free places only: resuming them never brings the number of issues in development above `FACTORY_MAX_ACTIVE`, when it is 1 or more.
3. They take the free places before the tries after an update, and those before new issues. While an issue whose wait has ended has no place, no update try and no new issue starts.
4. Among themselves they go by the priority of their request (must, should, could, then none), then the lowest number. The request in focus does not hold them back.
5. With `FACTORY_MAX_ACTIVE=0`, every issue whose wait has ended is resumed, with no limit on how many, and nothing new is launched.
6. An issue resumed this way that stops to wait again gives its place back.
7. Every other relaunch (usage limit, retry after an error, repair, owner comment) keeps its place as today, and a run started by hand still ignores the places.

**Acceptance examples**
- `FACTORY_MAX_ACTIVE=1`, #20 waits for open #10, nothing is running, and #30 is ready with nothing holding it → #30 is launched; before the launch the summary counts 0 of 1 in development.
- `FACTORY_MAX_ACTIVE=2`, #21 waits for #20 and #20 waits for open #10 → neither takes a place.
- `FACTORY_MAX_ACTIVE=1`, #20 (request `should`) and #21 (request `must`) waited for #10, now closed, and nothing is running → #21 is resumed; #20 is listed as waiting for a place and gets no comment; no new issue is launched.
- `FACTORY_MAX_ACTIVE=1`, #10 is closed, #20 waited for it and #30 is running → #20 is listed as waiting for a place; when #30 ends, #20 is resumed before any new issue.
- One free place, #20 whose wait has ended and #25 due a try after an update → #20 takes the place; #25 waits for a later pass.
- `FACTORY_MAX_ACTIVE=0`, #20 and #21 waited for #10, now closed → both are resumed; no new issue is launched.
- Every issue in the factory waits for base bug #40, which was never launched → #40 is launched.

**Feature path**
1. Run `factory supervise --dry-run` in a project where an issue waits for an open issue → its line says `free` and the queue line does not count it.
2. Let the supervisor run with a ready issue in the queue → that issue is launched.
3. Close the issue that was waited for while every place is taken → the summary lists the waiting issue as waiting for a place.
4. Let a place become free → the next pass resumes the waiting issue where it stopped.

**Out of scope**
- Launching first the issue that others wait for: sibling use case of #271.
- Passing the focus on when a wait cannot end without the owner: sibling use case of #271.
- Listing new issues held for lack of a place: sibling use case of #271.
- Changing the default of `FACTORY_MAX_ACTIVE`.

**Documentation**
- `core/docs/WORKFLOW.md`, *Supervisor and repair*: an issue that waits for another takes no place; when it resumes, in what order, and what `FACTORY_MAX_ACTIVE=0` does.
- `docs/OPERATING.md`: the `waiting-issue` and `base-bug` rows and the `FACTORY_MAX_ACTIVE` text say that a waiting issue takes no place and resumes when one is free, and that `0` still resumes it.
- `docs/OPERATING.md`, *Giving it work*: remove the entry "When the queue locks itself" (#284), since the queue no longer locks this way.
- `docs/GITHUB.md`, the `FACTORY_MAX_ACTIVE` row: issues that wait for another issue do not count.
- The header comment of `core/bin/supervisor.mjs`, which defines "in development".
- `changelog.d/` fragment: "An issue that waits for another issue, or for a base bug, no longer takes a place in development, so it cannot stop the queue. It resumes when that issue closes and a place is free, before new work; with `FACTORY_MAX_ACTIVE=0` it still resumes."

**Depends on** nothing.


## Comments by trusted authors

