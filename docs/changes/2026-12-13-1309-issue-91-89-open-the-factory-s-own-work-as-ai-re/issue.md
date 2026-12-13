# Issue #91 [#89] Open the factory's own work as ai-requests in the owner's priority queue

Part of #89

**Outcome**
Everything the factory launches belongs to a request: the owner's, or one the factory opens itself (`type:ai-request`). The owner sees the factory's own work in the same queue, with a priority they can lower or raise, and their own requests go first.

**Situation**
The factory opens `base-bug` issues, technical tasks (triage follow-ups) and split sub-issues. A follow-up outlives its parent: when the parent was not part of a request (#76, a follow-up of the closed bug #67), nothing places it in the queue of #90.

**Visible behavior**
- A follow-up of a use case whose request is still open stays a `type:technical` sub-issue of that request and follows its priority.
- A `base-bug`, a follow-up whose parent belongs to no open request, and a bug the factory finds are opened as a `type:ai-request`, with the work as a `type:technical` sub-issue of it.
- The factory gives an ai-request a `priority:*` label when it opens it: `must` for a base bug or anything blocking the issue in the factory, `should` for a bug, `could` for an improvement or documentation.
- The owner may change that label; the factory never changes it again.
- Order: a `base-bug` goes ahead of everything. Otherwise ai-requests share the MoSCoW order of #90, and at the same priority the owner's requests go first.
- Split sub-issues follow their use case, and so its request.
- The summary and `--dry-run` show each ai-request's priority and whether the factory or the owner set it.

**Decision rules**
1. The factory puts a `priority:*` label only on an ai-request it opens, and only at creation.
2. Use cases and technical tasks never carry a priority of their own.
3. An ai-request is a request for every rule of #90 (focus, `won't`, conflicting labels).
4. The `type:ai-request` label is created when missing.

**Acceptance examples**
- A `must` request ready and a `base-bug` open → the base bug first.
- An owner request `should` and an ai-request `should`, both ready → the owner's first.
- An ai-request opened as `should`, the owner relabels it `could` → it waits behind every `should` request; the next supervisor pass keeps `could`.
- Triage opens a follow-up of a use case of open request #89 → `type:technical` sub-issue of #89.
- Triage opens a follow-up of a closed loose bug (as #76 of #67) → a new `type:ai-request` with `priority:could` holding it.

**Feature path**
1. Make the factory open a base bug while a `must` request is ready → `factory supervise --dry-run` → the base bug's ai-request is next, priority set by the factory.
2. Relabel an ai-request `wont` → dry run → its work is listed as `priority won't`.

**Out of scope**
- Removing `ai-dev`: #92. Converting existing factory issues: #94.

**Documentation**
- `core/docs/WORKFLOW.md`, `docs/OPERATING.md` and `docs/GLOSSARY.md`: the `type:ai-request` type, when the factory opens one, the priority it gives, that the owner may change it, and the order against owner requests and base bugs.
- `CHANGELOG.md` entry.

**Depends on**
- #90 Order and gate the supervisor queue by the MoSCoW priority of requests



## Comments by trusted authors

