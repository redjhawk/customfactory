# Issue #197 [#196] Keep both sides of a conflict of added tests in a locked test file

Part of #196

**Outcome**
The owner is no longer stopped by a conflict in a locked test file when the change and the base branch only added lines there: the factory keeps both sides, locks the tests again and goes on; it still stops for a conflict where either side changed what the other relies on.

**Situation**
After the TDD red commit, the factory merges the base branch into the change before each implementation round (`sync_base`), and later at the merge stage (#108). A conflict in a locked test file is left to the owner (`resolve_conflicts no-tests`, stop `merge-conflict`), because the merge agent must not rewrite tests the change was built against. In practice the conflicts seen so far (#154, #158) were two lists of new cases appended at the same place, or two names added to the same line, where keeping both is the only answer. After such a merge the factory recomputes `tests.lock` and records the merge commit as the new test reference, as it already does for a merge without conflicts.

**Visible behavior**
- A merge whose only conflicts in locked test files are additions on both sides (neither side removed or changed a line of the common version in that block) is resolved by keeping both sides, the change's lines first, then the base's; the merge commit becomes the test reference and `tests.lock` is recomputed; the run goes on.
- Conflicts in other files of the same merge are resolved by the merge agent as today.
- When any conflicted block of a locked test file has a line of the common version removed or changed by either side, the run stops for the owner as today (`merge-conflict`), and the comment names that file and says that a side changed existing test lines.
- The progress comment and the run's log say which locked test files were merged by keeping both sides.
- The whole suite then runs as usual: a test that fails after the merge goes back through the existing paths (implementation, or a test problem).

**Decision rules**
1. "Only additions" is decided per conflicted block against the common ancestor: both sides keep every ancestor line of the block unchanged and in order.
2. Keeping both sides never drops a line of either side; the order is the change's lines, then the base's.
3. A sensitive file or markers left anywhere stop the run as today, whatever the test files.
4. The automatic resolution happens only for locked test files and `FACTORY_LOCKED_EXTRA` files; other files keep going to the merge agent.
5. The same rule applies wherever the factory merges the base branch after the TDD red commit, including the merge stage of #108 once it exists.

**Acceptance examples**
- The change appends cases #158 at the end of `tests/priority-migration.test.sh`, `main` appends cases #157 at the same place → merged with both, #158 first; `tests.lock` recomputed; implementation continues.
- The change adds `tests/interview.test.sh` to a list line that `main` also extended → that line is a changed ancestor line on both sides → stop `merge-conflict`, naming the file.
- The change adds a case, `main` rewrites an existing helper in the same block → stop `merge-conflict`, naming the file.
- A conflict of additions in a locked test plus one in `CHANGELOG.md` → the test file merged with both, `CHANGELOG.md` resolved by the merge agent, run continues.

**Feature path**
1. Bring a change past its TDD red commit, then push to the base branch a commit that appends a different test case at the same place of the same locked test file → run the factory → the run continues into implementation without stopping, both cases are in the file, and the run's log names the file as merged keeping both sides.
2. Repeat with a base commit that edits an existing line of that block → the run stops with `merge-conflict`, naming the file.

**Out of scope**
- Conflicts in locked test files where a side changed existing lines: they stay with the owner.
- Updating a ready pull request at the merge stage: that is #108.

**Documentation**
- `core/docs/WORKFLOW.md`: where the base branch is merged and how a conflict in a locked test file of additions only is resolved.
- `docs/OPERATING.md`, `merge-conflict` row: the owner is asked only when a side changed existing test lines.
- The functional specification of the merge of the base branch (new requirements), linked from `docs/FUNCTIONAL_SPECIFICATIONS.md`.
- The changelog entry of the change.

**Depends on**
- nothing.


## Comments by trusted authors

