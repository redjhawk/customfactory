# Issue #86 [#85] Group each stage of a factory run in the Actions log

Part of #85

**Outcome**
The owner opens a factory run in GitHub Actions and finds each stage as its own collapsible section, so they can read one stage's output, live, without scrolling through the others.

**Situation**
All stages run in the single `Factory` step of `factory.yml`, producing one flat log. Use case 2 links each stage to its place in the log, so the log must be divided by stage first.

**Visible behavior**
- A run that executes several stages shows one collapsible group per stage in the `Factory` step, named after the stage with its attempt and round (`implement · attempt 2 · round 1`).
- The output of a stage, its agent and its gate fall inside its group. A gate failure is the last thing in the group.
- A local run (`factory run`) prints the same stage headers as plain lines.

**Decision rules**
1. Each stage attempt is a group of its own. A retried stage shows two groups.
2. Nothing the factory prints between stages is lost: it appears outside any group.

**Acceptance examples**
- A run from `spec` to `techspec` → 4 groups in order: spec, usecases, testcases, techspec.
- `tests` fails its gate once and then passes → two `tests` groups, attempt 1 and attempt 2.

**Feature path**
1. Label an issue for the factory → the run starts in Actions.
2. Open the run's `Factory` step → one collapsed group per stage, the current one growing live.

**Out of scope**
- The issue comment and the links to the groups: use case 2.

**Documentation**
- `core/docs/WORKFLOW.md` and `docs/OPERATING.md`: how a run's log is grouped by stage and how to find a stage in it.
- `CHANGELOG.md` entry.

**Depends on**
- nothing.



## Comments by trusted authors

