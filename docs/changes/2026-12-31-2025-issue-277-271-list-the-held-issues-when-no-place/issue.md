# Issue #277 [#271] List the held issues when no place is free

Part of #271

**Outcome**
The owner can tell from any supervisor summary why an issue has not been launched, also when the factory is full.

**Situation**
Today the supervisor considers new issues only when a place is free. With every place taken, or while it waits for a usage limit, the summary shows neither the issues that are ready nor those held for another reason. In redjhawk/atalaya nothing in the summary pointed to #242, the issue everything waited for. The issue numbers in the rules and examples are illustrative, not issues of this repository.

**Visible behavior**
- No place is free → each issue the queue considers has one `not launched` line with one reason; an issue that is ready says `no free place`.
- The factory waits for a usage limit → the same lines, with the usage limit as the reason of the ready issues.
- Stopped issues wait for a listed issue → its line also names them, for example `#242 not launched: no free place; #228, #229 wait for it`.
- `factory supervise --dry-run` prints the same lines and launches, labels and comments nothing.

**Decision rules**
1. An issue held for another reason (`no priority`, `priority won't`, `conflicting priority labels`, `label factory-hold`, `blocked by #N`, `request #N comes first`) shows that reason, the same one it shows when a place is free.
2. `no free place`, or the usage limit, is given only to an issue that could be launched in this pass if there were a place. When both apply, the reason is the usage limit.
3. Each issue has exactly one `not launched` line, and the lines go by issue number.
4. The ranking agent is not called when nothing can be launched, and the queue line shows no order.
5. When a place is free, the ready issues stay in the queue line's order as today, with no `not launched` line.
6. With `FACTORY_MAX_ACTIVE=0`, ready issues say `no free place`.
7. Listing the issues never launches, comments on or labels any of them.

**Acceptance examples**
- `FACTORY_MAX_ACTIVE=2`, two issues running, #242 ready and awaited by #228 and #229 → `queue: 2 of 2 in development`, and #242's line says `no free place` and that #228 and #229 wait for it.
- `FACTORY_MAX_ACTIVE=1`, one issue running, #30 ready in the request in focus, #31 of a request without a priority, #32 of another request → three lines: `no free place`, `no priority` and `request #N comes first`.
- An issue waits for the usage limit and #30 is ready → #30's line gives the usage limit as the reason.
- Every place taken and five ready issues → no ranking agent runs.
- One free place and two ready issues → one is launched, the other is in the queue order, and neither has a `no free place` line.

**Feature path**
1. With every place taken, open the summary of the latest supervisor run → every issue that has not been launched is listed with its reason.
2. Run `factory supervise --dry-run` → the same lines.
3. Let a place become free → the next summary shows the queue order as today.

**Out of scope**
- Changing the order of the queue or which issues are launched.
- Listing issues the summary leaves out on purpose today (untrusted authors, requests).
- Showing this information on the issues themselves.

**Documentation**
- `core/docs/WORKFLOW.md`, *Supervisor and repair*: the held issues are listed also when no place is free or during a usage limit, and the new reasons.
- `docs/OPERATING.md`: what `no free place` and "wait for it" mean in the summary, next to the other reasons.
- `changelog.d/` fragment: "The supervisor's summary lists the issues that were not launched, each with its reason, also when no place is free or while it waits for a usage limit, and names the stopped issues that wait for them."

**Depends on** #275 Launch first the issue that stopped issues wait for


## Comments by trusted authors

