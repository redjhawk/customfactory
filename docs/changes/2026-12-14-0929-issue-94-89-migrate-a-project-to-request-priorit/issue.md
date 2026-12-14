# Issue #94 [#89] Migrate a project to request priorities on factory update

Part of #89

**Outcome**
After updating, a project's queue keeps working without the owner relabelling by hand, and the owner sees what was decided.

**Situation**
Existing projects have requests without MoSCoW labels, some `priority:high`/`priority:low` labels, and `ai-dev` labels.

**Visible behavior**
- `factory update` labels every open request without a priority with one the ranking agent proposes; `priority:high` becomes `must`, `priority:low` becomes `could`.
- The `ai-dev` label is removed from every issue; issues in the factory go on by their `factory:<stage>` label.
- Every open `type:technical` or `base-bug` issue with no open request behind it becomes the sub-issue of a new `type:ai-request`, with the priority rules of #91.
- The update notice lists each request with the priority given and a one-line reason, each ai-request created, and every open loose issue for the owner to turn into a request.

**Decision rules**
1. A request that already has a MoSCoW label keeps it.
2. An issue running when the update happens is not interrupted.

**Acceptance examples**
- Open requests #10 (`priority:high`) and #11 (no label) → #10 `must`; #11 gets the agent's choice, listed with its reason.
- Open follow-up #76 of closed loose bug #67 → sub-issue of a new ai-request with `priority:could`, listed.
- A loose open issue #30 → unchanged, listed in the notice.

**Feature path**
1. On a project with requests, `priority:high` and `ai-dev` labels, run `factory update` → requests relabelled, `ai-dev` gone, notice lists choices and loose issues.

**Out of scope**
- Nothing further.

**Documentation**
- `docs/UPDATING.md` (or `core/docs/UPDATING.md`) and `CHANGELOG.md`: what the update changes (priorities given, `ai-dev` removed, ai-requests created, loose issues listed) and what the owner should review afterwards.
- `CHANGELOG.md` entry.

**Depends on**
- #91 Open the factory's own work as ai-requests in the owner's priority queue
- #92 Launch factory runs only from the queue or by dispatch, without the factory label
- #93 Ask for the priority, the documentation and one question at a time in /factory-request





## Comments by trusted authors

