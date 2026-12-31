# Issue #276 [#271] Pass the focus on when a wait cannot end without the owner

Part of #271

**Outcome**
The factory stays busy, and the owner learns which decision is missing, when stopped work waits for something that cannot move without them.

**Situation**
The focus already passes to the next request when every open issue of the request in focus waits for a person and it has no candidate. But an issue that waits for one outside the factory, or for one that waits for it in turn, counts today as going on without the owner. Its request therefore keeps the focus and holds every other request, even when the awaited issue carries `factory-hold` or its request has no priority. A split issue has no run of its own; it closes when its sub-issues do. The issue numbers in the rules and examples are illustrative, not issues of this repository.

**Visible behavior**
- Every issue in the factory of the request in focus is in a wait that cannot end without the owner, or waits for a person as today, and the request has no candidate → the focus passes to the next request, as it does for unanswered questions.
- The summary names the cause of each such wait: the issue that is held and what holds it, or the issues that wait for each other.
- The owner removes the cause → at the next pass the request takes part in the choice of the focus again.

**Decision rules**
1. A wait cannot end without the owner when, followed through its chain and the open sub-issues of split issues, it reaches an unlaunched issue held by `factory-hold` or another excluding label, by a request with no priority, `priority:wont` or conflicting priorities, or by an untrusted author.
2. A wait also cannot end without the owner when it comes back to an issue of its own chain, including an issue that waits for itself.
3. An unlaunched issue's own open dependencies are followed the same way. A dependency that can go on by itself leaves the wait as one that goes on.
4. When a split issue has several open sub-issues, one that cannot go on without the owner is enough.
5. A wait for an issue that is running, that the factory will resume, or that can be launched goes on without the owner: its request keeps the focus as today.
6. When the state of an issue in the chain cannot be read, the wait counts as one that goes on.
7. The focus comes back by today's rules: having waited gives no precedence.
8. No comment or label is added, and nothing running is stopped.

**Acceptance examples**
- Request #140 in focus has only #228, which waits for #242 labelled `factory-hold`; request #150 has ready #155 → #155 is launched; the summary says that #228 waits for #242, held by `factory-hold`.
- The same, with #242 not held but its request without a priority → #155 is launched; the cause given is `no priority`.
- Request #140 has only #12 and #15, which wait for each other → the focus passes on; the summary says that #12 and #15 wait for each other.
- Request #140 has only #228, which waits for #242, now running → #140 keeps the focus.
- Request #140 has only #228, waiting for held #242, and also ready #230 → #140 keeps the focus and #230 is launched.
- The owner removes `factory-hold` from #242 → at the next pass with a free place #242 is launched, and the summary no longer reports the wait.

**Feature path**
1. Put `factory-hold` on an unlaunched issue that a stopped issue of the request in focus waits for.
2. Run `factory supervise --dry-run` with a ready use case in another request → that use case is next, and the summary names the wait and what holds it.
3. Remove the label and run it again → the awaited issue is next, and the cause is gone.

**Out of scope**
- Notifying the owner on the issue with a comment or a label.
- Breaking a circular wait automatically.
- `FACTORY_QUEUE_BY_REQUEST=off`: there is still no request in focus; the summary names the causes all the same.

**Documentation**
- `core/docs/WORKFLOW.md`, *One request at a time*: which waits count as waiting for the owner, and the summary lines that name the cause.
- `docs/OPERATING.md`: what the owner does when the summary names a held issue or a circular wait.
- `docs/GLOSSARY.md`: update **Issue that waits for a person** with these waits.
- The header comment of `core/bin/supervisor.mjs` that describes the focus.
- `changelog.d/` fragment: "The queue no longer stands still when the request in focus only waits for an issue you hold back, or for issues that wait for each other: the focus passes to the next request and the summary names the cause."

**Depends on** #275 Launch first the issue that stopped issues wait for


## Comments by trusted authors

