# Issue #90 [#89] Order and gate the supervisor queue by the MoSCoW priority of requests

Part of #89

**Outcome**
The owner decides which request the factory develops next with one label, and nothing without a priority is launched.

**Situation**
Today the queue orders by the optional `priority:high`/`priority:low` labels, then a ranking agent. The request in focus is the lowest-numbered one. Launching a use case costs 5-15 USD.

**Visible behavior**
- A request labelled `priority:must`, `priority:should` or `priority:could` makes its use cases candidates. Order: must > should > could, then sub-issue order within the request, then the ranking agent, which never reorders across priorities.
- A request with no priority label: none of its use cases launched; the summary says `no priority`.
- `priority:wont`: request stays open, none of its use cases launched; summary says `priority won't`.
- Two or more `priority:*` labels: skipped as `conflicting priority labels`.
- A `priority:*` label on anything but a request is ignored; summary says `priority only applies to requests`.
- One use case is set aside with `factory-hold`; the rest of its request goes on.
- `factory supervise --dry-run` shows every candidate's priority and every exclusion's reason.

**Decision rules**
1. Request in focus: the highest priority, then the lowest number. A request with an issue already in the factory keeps the focus until it has none left; a new `must` does not interrupt it.
2. A request whose use cases are all held, `won't` or closed is not in focus.
3. A label change applies at the next supervisor pass; nothing running is stopped.

**Acceptance examples**
- #118 `could`, #119 `must`, both ready → #119's use cases first.
- #121 `wont` → nothing launched, stays open; relabelled `should` → candidates at next pass.
- #118 `should`, use case "FDN docs" with `factory-hold` → the other nine developed in order.
- #118 has a use case in development, #119 becomes `must` → #118 keeps focus until nothing of it is in the factory.
- Request with `priority:must` and `priority:could` → skipped, `conflicting priority labels`.

**Feature path**
1. Two ready requests, `could` and `must` → `factory supervise --dry-run` → the `must` one's first use case is next; each candidate shows its priority.
2. Label the `must` request `wont` → dry run again → its use cases are listed as `priority won't`.

**Out of scope**
- Issues the factory creates and loose issues: the next use case. Removing `ai-dev`: a later use case.
- Due dates or numeric priority within a level.

**Documentation**
- `core/docs/WORKFLOW.md` (supervisor section) and `docs/OPERATING.md`: the MoSCoW labels, that priority is only on requests, the queue order, the request in focus, `won't`, conflicting labels, `factory-hold` for one use case, the summary reasons.
- Remove every mention of `priority:high`/`priority:low`.
- `CHANGELOG.md` entry.

**Depends on**
- nothing (the owner put request #89 first, ahead of #97 and #110).


## Comments by trusted authors

