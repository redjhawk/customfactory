# Issue #290 [#288] Close a split issue once its components are finished, whoever merged them

Part of #288

**Outcome**
The owner of a monorepo project merges the last component of a split change by hand, as the factory asked, and the split issue closes by itself. The issues that wait for it resume with no further action from the owner.

**Situation**
- A change across components is split: the split issue gets one sub-issue per component. It should close once they are all merged.
- Today only a factory run that merges the last component closes the split issue. When the owner merges it by hand (a one-way door or a sensitive path, which the factory never merges), the split issue stays open, the issues that wait for it stay stopped, and the supervisor's summary says `last run success, no stop`.
- Seen in redjhawk/atalaya#151 (factory 1.9.0): redjhawk/atalaya#242 was merged by hand, and redjhawk/atalaya#228 resumed only after redjhawk/atalaya#151 was closed by hand.
- That run only checks that no other sub-issue is open. A component closed without a merge already counts as finished, but the comment says "Every component of this change is merged".
- Starting point: the supervisor already closes finished requests on every pass (docs/specifications/request-closing).

**Visible behavior**
- The owner merges the last component by hand → on its next pass, the supervisor comments on the split issue, closes it, and names it in its summary.
- A factory run merges the last component → the run closes the split issue at once, as today, with the same comment.
- An issue that waits for the split issue resumes under the existing rules, once a place is free.
- Every component was closed without a merge → the split issue stays open, and the summary says on every pass that no component was merged and that it waits for the owner.
- A component is still open → the split issue is unchanged.
- GitHub cannot be read, or the closing fails → the split issue stays open, the summary gives the reason, and the next pass tries again.

**Decision rules**
1. A split issue is an open issue that the factory split by component. Requests and use cases with other sub-issues are not split issues, and this change never closes them.
2. A component is finished when its sub-issue is closed, whoever closed it and for whatever reason. It is merged when a merged pull request closed its sub-issue.
3. A split issue is closed when all its component sub-issues are finished and at least one is merged.
4. When all are finished and none is merged, it stays open, is reported in the summary, and gets no comment.
5. The closing comment lists each component's sub-issue: the merged ones with their pull request, the others as closed without a merge. It says that every component is merged only when that is true.
6. A split issue that the owner reopened after the factory closed it stays open until it has a new sub-issue and all its sub-issues are finished again.
7. Closing does not wait for a release.
8. `factory-hold` on the split issue does not prevent the closing.
9. Split issues that already met rule 3 before the update are closed on the first pass after it.
10. A pass that repeats an interrupted closing adds no second closing comment.
11. A dry run changes nothing on GitHub and shows what it would close.

**Acceptance examples**
- Three components, two merged by the factory and the last by the owner → the next pass closes the split issue; its comment lists three merged components with their pull requests.
- An issue stopped with `waiting-issue` on that split issue, with a free place → it resumes.
- Three components, two merged and one closed as not planned → the split issue closes; its comment lists two merged and one closed without a merge.
- Two components, both closed as not planned → the split issue stays open; two passes give two summary lines and no comment.
- Two components, one merged and one open → the split issue stays open.
- The owner reopens a split issue the factory closed → the next pass leaves it open. A new sub-issue is added and merged → the next pass closes it.
- A split issue with `factory-hold` and every component merged → it closes.
- The sub-issues cannot be read → the split issue stays open, the summary says why, and the other split issues are still checked.
- A factory run merges the last component after another was closed as not planned → the run closes the split issue, and its comment does not say that every component is merged.

**Feature path**
1. In a project with several components, let the factory split a change → the split issue has one sub-issue per component.
2. Let the factory merge all components but one, which stops with `one-way` → the split issue stays open.
3. Merge that component's pull request by hand → its sub-issue closes.
4. Wait for the next supervisor pass → the split issue has the closing comment and is closed, and the summary names it.
5. Look at an issue that waited for the split issue → it has resumed, or waits for a free place.

**Out of scope**
- Opening no sub-issue for a component that is not affected: #289.
- Which changes the factory leaves to the owner to merge.
- How requests are closed, and the order in which waiting issues resume.

**Documentation**
- docs/MONOREPOS.md: when a split issue closes, also after a merge by hand; what happens when a component is closed without a merge, when none is merged, and when the owner reopens the split issue.
- docs/OPERATING.md: the owner does not close the split issue after merging the last component by hand; the new summary lines and what to do about the one that waits for the owner.
- core/docs/WORKFLOW.md: the supervisor's rule for closing split issues.
- docs/GLOSSARY.md: the term "split issue".
- CHANGELOG.md, through a fragment in changelog.d/: a fix, "A split issue closes once its components are finished, also when the owner merged the last one by hand", with an optional note that split issues already stuck close on the first pass after the update.

**Depends on**
- nothing.


## Comments by trusted authors

