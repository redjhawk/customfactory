# Issue #87 [#85] Show the stages of a change in a progress comment on its issue

Part of #85

**Outcome**
On any issue in the factory, the owner sees every stage the change will go through, which one is running, and how each ended. One click takes them to that stage's log.

**Situation**
Today the issue shows only the `factory:<stage>` label, plus a comment when the run stops. #86 gives each stage its own section in the Actions log.

**Visible behavior**
- When a run starts on an issue, one progress comment appears. Every later stage change edits it, and the factory never adds a second one. The issue body is never touched.
- The comment lists the stages this change will go through, in order, each with a state: pending ⬜, running 🔄 (in bold, with its attempt and round), passed ✅, failed ❌, stopped waiting for the owner ⏸, or skipped (struck through, with the reason: small change, configured skip, no split, no verify for a component without a system).
- Each stage that ran links to its log in the Actions run that ran it. Stages from earlier runs keep their links.
- A failed stage shows a one-line reason (failed gate, blocked, usage limit, error) and a collapsed block with the last lines of the gate's output. The existing stop comment is still posted.
- When the change goes back to an earlier stage (triage → implement, test problem → tests), the comment shows a new round from that stage, and the earlier round stays visible.
- In a local run the comment is kept the same way, without links.

**Decision rules**
1. One progress comment per issue, ever. A resumed or relaunched run edits it.
2. Only one stage is running at a time. When the run stops, no stage shows as running.
3. Skipped stages are decided from the same rules the run uses to skip them, never listed by hand.
4. A failure to update the comment never stops the factory.

**Acceptance examples**
- An issue labelled `factory:small` → spec, testcases, tests, implement, verify, pr, review, triage, merge listed; usecases and techspec struck through, marked as a small change.
- A run in `implement`, attempt 2, round 1 → implement in bold with 🔄 and "attempt 2 · round 1"; everything before it ✅ with links.
- The `tests` gate fails twice → tests ❌ "gate failed", the gate's last lines in a collapsed block, and a stop comment posted as today.
- A run stopped for a usage limit and relaunched the next day → the same comment, stages from the first run linking to the first run and new stages to the new one.

**Feature path**
1. Label an issue for the factory → a progress comment appears with spec 🔄 and the rest ⬜.
2. Wait for the change to advance → the same comment updates, with passed stages linked.
3. Click the running stage → the Actions log opens at that stage's section, live.
4. Make a gate fail → the stage shows ❌, the reason and the gate output; the stop comment arrives as before.

**Out of scope**
- Progress of `repair` and `tickets` runs: a later issue.
- The Actions job summary: the next use case.

**Documentation**
- `core/docs/WORKFLOW.md`: the progress comment, its states and links, and that it is edited, never repeated.
- `docs/OPERATING.md`: how the owner follows a change and finds a failure from the issue.
- `CHANGELOG.md` entry.

**Depends on**
- #86 Group each stage of a factory run in the Actions log



## Comments by trusted authors

### redjhawk at 2026-12-10T23:24:11Z

I wrote the `docs/OPERATING.md` part of FR-PROGRESS-019 on `ai-dev/issue-87` (two bullets under "Following a change": the progress comment, and finding a failure from it), since the code stages cannot write `docs/`. Both TC-032 checks pass. Resume at `implement`; the rest of FR-PROGRESS-019 (`core/docs/WORKFLOW.md`, `CHANGELOG.md`) is within the code paths.

