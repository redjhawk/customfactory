# Issue #275 [#271] Launch first the issue that stopped issues wait for

Part of #271

**Outcome**
The owner's stopped work is unlocked as early as possible: the issue it waits for is launched before unrelated work, without anyone dispatching it by hand.

**Situation**
Once waiting issues take no place, the free place can still go to unrelated work. In redjhawk/atalaya, #229 waits for #228, #228 waits for #151, and #151 was split by component: it closes only when its open sub-issue #242, never launched, is merged. #242 belongs to another request than #228 and #229, so the request in focus can hold it back. Base bugs already go first in the queue. The issue numbers in the rules and examples are illustrative, not issues of this repository.

**Visible behavior**
- A stopped issue waits, directly or through a chain, for an issue that was never launched → that issue is launched before unrelated work, also when its request is not in focus or has a lower priority.
- The issue at the end of the chain is held by one of the owner's controls or by its own open dependencies → it is not launched and keeps its `not launched` reason, which also names the issues that wait for it; nothing changes on GitHub.

**Decision rules**
1. Only issues in the factory stopped with `waiting-issue` or `base-bug` move another issue ahead. A dependency named by an issue that was never launched moves nothing ahead, unless that issue is itself awaited.
2. The wait is followed through issues that wait in turn, from a split issue to its open sub-issues, and from an awaited issue to the open issues it depends on. Every unlaunched issue reached this way is an awaited issue.
3. An awaited issue is not held by the request in focus, and goes before candidates of a higher priority. Launching it does not by itself put its request in focus ahead of the request that has it by today's rules.
4. An awaited issue is still not launched when it carries `factory-hold` or another excluding label, its request has no priority, `priority:wont` or conflicting priorities, it depends on an open issue, or its author is not trusted.
5. The free places go, in this order, to: issues whose wait has ended, tries after an update, base bugs, awaited issues, the rest of the queue.
6. Among awaited issues the order is the priority of their request (must, should, could, then none), then the lowest number.
7. The order holds with `FACTORY_QUEUE_BY_REQUEST=off` too.
8. With `FACTORY_MAX_ACTIVE=0` no awaited issue is launched.

**Acceptance examples**
- One free place; #229 waits for #228, #228 for #151, split, whose only open sub-issue #242 was never launched; request #140 of #228 and #229 is in focus and has ready #230 → #242 is launched, and #230 waits for a later place.
- The same, with #242's request `priority:could` and #140 `priority:must` → #242 is still launched first.
- The same, with #242 labelled `factory-hold` → #242 is not launched; its line gives `label factory-hold` and names #228 and #229 as waiting for it.
- #20 is stopped waiting for #10, which depends on open #9, never launched → #10 stays `blocked by #9` and is not launched, and #9 is awaited too: it is launched first.
- #31, never launched, says it depends on #30, and no stopped issue waits for #30 → #30 keeps its ordinary place in the queue.
- Base bug #40 and awaited issue #242 are both ready with one free place → #40 is launched first.

**Feature path**
1. Have an issue in the factory stop because it needs the change of an issue that was never launched, of another request.
2. Run `factory supervise --dry-run` → the awaited issue is first in the queue order, before the request in focus.
3. Let the supervisor run → the awaited issue is launched, and its launch comment says that the stopped issues wait for it.
4. Merge it → the issues that waited for it resume.

**Out of scope**
- Moving an issue ahead because of a dependency between unlaunched issues that no stopped issue waits for.
- Launching an issue against the owner's hold or priority.
- What happens to the focus while an awaited issue is held: sibling use case of #271.
- Showing awaited issues when no place is free: sibling use case of #271.

**Documentation**
- `core/docs/WORKFLOW.md`, *Supervisor and repair*: the order for the free places, what an awaited issue is, how chains and split issues are followed, and what still holds one back.
- `docs/OPERATING.md`, *Giving it work*: an issue that stopped issues wait for goes ahead of other work, except when the owner holds it.
- `docs/GLOSSARY.md`: **Awaited issue**, an issue never launched that an issue stopped in the factory waits for, directly or through a chain.
- The header comment of `core/bin/supervisor.mjs` that describes the queue order.
- `changelog.d/` fragment: "The supervisor launches first the issue that stopped issues wait for, following chains and the sub-issues of a split issue, also when it belongs to a request that is not in focus."

**Depends on** #274 Free the place of an issue that waits for another


## Comments by trusted authors

