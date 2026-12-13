# Issue #130 [#127] Teach test authors to keep tests independent and not tied to the latest entry

Part of #127

**Outcome**
The test author of every project writes tests that do not depend on each other or on what is newest in a growing file.

**Situation**
The `factory-testing-rules` skill, which test authors read in every project, says nothing about shared test data or growing files.

**Visible behavior**
- The skill gains two rules: each test prepares its own data and never depends on what another test left; no test checks "the latest entry" of something that grows (a changelog, a history), only the entry it is about.
- Its evaluation shows a test author applying them (ADR 0004).

**Decision rules**
1. Both rules are written for any project, not only the factory.

**Acceptance examples**
- A test author asked to check the changelog entry of version X → reads section X, not the topmost.
- A test author writing two scenarios on fixtures → each creates its own.

**Feature path**
1. Run the skill's evaluation → its scenarios pass at their bar.

**Out of scope**
- The factory's own tests: the sibling use cases.

**Documentation**
- The skill itself and its installed copies; `core/docs/SKILLS.md` once #122 exists; `CHANGELOG.md` entry.

**Depends on**
- nothing.


## Comments by trusted authors

