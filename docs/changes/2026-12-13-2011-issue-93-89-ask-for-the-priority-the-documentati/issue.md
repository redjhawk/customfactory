# Issue #93 [#89] Ask for the priority, the documentation and one question at a time in /factory-request

Part of #89

**Outcome**
Every request prepared with the owner leaves the session with its priority set, its use cases say what documentation they change, and the owner answers one question at a time.

**Situation**
Priorities live only on requests (#90). Today neither the skill nor the installer knows them. The skill also asks a whole round of questions at once, has no documentation section in its use case template, and tells the owner to add the factory label, which #92 removes.

**Visible behavior**
- `/factory-request` asks the MoSCoW priority of the request, with a recommendation, and adds the label when it creates the request.
- `factory doctor` and the installer create `priority:must`, `priority:should`, `priority:could` and `priority:wont`.
- `factory tickets` publishes no priority on use cases.
- `/factory-request` asks one question per message, with its recommendation, and waits for the answer before the next.
- The use case template has a **Documentation** section, before **Depends on**: the user documents the change updates and what they must say, or `none` with the reason, plus the changelog entry.
- The skill no longer mentions the factory label: the use cases it creates are left to the supervisor's queue, and it says how to launch one by hand (dispatch or `factory run`).

**Decision rules**
1. Only the request gets a priority label; its use cases get none.
2. No use case is written without a Documentation section.

**Acceptance examples**
- A session where the owner answers `should` → the request is created with `priority:should`, its use cases with none.
- A need with three open decisions → three messages, one question each.
- Every use case created by the skill has a Documentation section.

**Feature path**
1. Install the factory in a new project → the four priority labels exist.

**Out of scope**
- Labelling existing requests: the migration use case.

**Documentation**
- The `/factory-request` skill itself (and its copies under `.agents/skills/` and `.claude/skills/`, and its evaluation, per ADR 0004), and `docs/OPERATING.md`/`README.md` where they describe preparing a request: the priority question and labels.
- `CHANGELOG.md` entry.

**Depends on**
- #90 Order and gate the supervisor queue by the MoSCoW priority of requests
- #92 Launch factory runs only from the queue or by dispatch, without the factory label




## Comments by trusted authors

