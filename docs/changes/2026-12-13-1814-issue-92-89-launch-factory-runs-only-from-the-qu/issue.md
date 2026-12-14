# Issue #92 [#89] Launch factory runs only from the queue or by dispatch, without the factory label

Part of #89

**Outcome**
Nothing starts the factory by accident: the supervisor's queue launches issues, and the owner can still launch one by hand on purpose.

**Situation**
Today the `ai-dev` label (`FACTORY_LABEL`) both starts `factory.yml` and marks issues as in the factory.

**Visible behavior**
- Adding a label to an issue no longer starts a run.
- The supervisor launches from the queue; the owner launches one issue with `factory run <n>` locally or the `factory.yml` dispatch with its number.
- Whether an issue is in the factory is read from its `factory:<stage>` label.
- Resuming a stopped issue works as today (usage limit, repair, owner comment).
- `FACTORY_LABEL` is gone from the configuration and the documentation; `factory tickets` and split sub-issues no longer add it.

**Decision rules**
1. A project with the supervisor off launches only by dispatch or locally.

**Acceptance examples**
- Owner adds `ai-dev` to an issue → no run starts.
- Dispatch `factory.yml` with issue 42 → run starts on #42, which gets `factory:spec`.
- #42 stopped at `factory:needs-input`, owner answers → run resumes as today.

**Feature path**
1. Dispatch `factory.yml` with an issue number → run starts, stage label appears.
2. Supervisor pass with a ready `must` request → its next use case is launched without any `ai-dev` label.

**Out of scope**
- Relabelling existing projects: the migration use case.

**Documentation**
- `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GITHUB.md`, `docs/CONFIGURATION.md`, `README.md`, `AGENTS.md` and its template: no factory label; launching by the queue, by dispatch or locally; `FACTORY_LABEL` removed.
- `CHANGELOG.md` entry.

**Depends on**
- #91 Order the issues the factory creates against the owner's requests



## Comments by trusted authors

