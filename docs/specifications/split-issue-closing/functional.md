# Close a split issue once its components are finished, whoever merged them

## Purpose

A change across components is split: the split issue gets one sub-issue per component and should close once they are all done. Today only a factory run that merges the last component closes it. When the owner merges the last component by hand (a one-way door or a sensitive path, which the factory never merges), the split issue stays open, and the issues that wait for it stay stopped. The owner wants the split issue to close by itself in every case, with a comment that tells truthfully which components were merged. Use case of #288 (issue #290).

## Actors

- **Owner**: merges a component's pull request by hand, closes or reopens issues, reads the split issue's comments and the supervisor's summary.
- **Supervisor**: on each pass (when a run ends and about every 15 minutes), checks every open split issue and closes the finished ones.
- **Factory run**: the run of a component's sub-issue that merges its pull request.

## Definitions

- **Split issue**: an open issue whose change the factory split by component in its `split` stage: the factory opened one sub-issue per component and posted on it the comment that lists them (the issue carries the stage label `factory:split`). Requests, and use cases or other issues whose sub-issues the factory did not open by component, are not split issues.
- **Component sub-issue**: any sub-issue of a split issue (those the factory opened per component, and any the owner added later).
- **Finished component**: a component sub-issue that is closed, whoever closed it and for whatever reason (completed or not planned).
- **Merged component**: a finished component closed by a merged pull request linked as closing it.
- **Split closing comment**: the comment the factory posts on a split issue when it closes it.

## Scope

- Every open split issue, including one labelled `factory-hold` and those that were already finished before this change.
- The supervisor's pass, its summary and `factory supervise --dry-run`.
- The factory run that merges a component.
- `docs/MONOREPOS.md`, `docs/OPERATING.md`, `core/docs/WORKFLOW.md`, `docs/GLOSSARY.md` and a changelog fragment.

## Exclusions

- Opening no sub-issue for a component the change does not affect (#289).
- Which changes the factory leaves to the owner to merge.
- How requests are closed (`docs/specifications/request-closing`), and the order in which waiting issues resume (`docs/specifications/waiting-issue-place`).
- Closing requests, use cases or other issues that are not split issues.
- Split issues already closed: never touched.
- Waiting for a release: a split issue closes as soon as its components are finished.

## Behaviour

### Success flows

- **Merged by hand**: the owner merges the last open component's pull request by hand. On its next pass the supervisor posts the split closing comment on the split issue, closes it, and names it in its summary.
- **Merged by a run**: a factory run merges the last open component. The run closes the split issue at once, with the same split closing comment.
- **Some closed without a merge**: every component is finished and at least one is merged; the others were closed without a merge. The split issue is closed the same way; its comment lists those components as closed without a merge and does not say that every component is merged.
- **Issues that wait for it**: an issue stopped with `waiting-issue` on the split issue resumes under the existing waiting-issue rules once the split issue is closed and a place is free.

### Split closing comment

- One line per component sub-issue, in ascending number order: its number and title, then its merged pull requests (`merged in #<pr>`, several separated by commas), or `closed without a merge`.
- Above the list, a first line that says `Every component of this change is merged.` when every component is a merged component, and otherwise `Every component of this change is finished; <k> of <n> merged.` (`k` merged components out of `n`).

### Not closed

- **None merged**: every component is finished and none is merged. The split issue stays open, gets no comment, and the summary has a line on every pass saying that no component was merged and that it waits for the owner.
- **Still open**: a component sub-issue is open. The split issue is unchanged, with no summary line about closing.
- **Reopened**: when the owner reopens a split issue the factory closed, the supervisor leaves it open, with no comment and no summary line about closing, while every one of its component sub-issues is listed in its latest split closing comment. Once it has a component sub-issue not listed there, it is closed again by the same rules, with a new split closing comment. A split issue closed by an earlier factory version, whose comment reads `Every component of this change is merged; the last one was #<n>.`, counts as listing every component sub-issue opened before that comment.

### Summary

- `#<n> split issue closed, <k> of <m> components merged` for each split issue the supervisor closed in the pass.
- `#<n> split issue kept open, no component merged, waiting for the owner` for each split issue in the *None merged* case.
- `#<n> split issue not checked, <reason>` when the information needed to decide could not be read.
- `#<n> split issue not closed, <reason>` when posting the comment or closing failed.

### Failure flows

- GitHub cannot be read (the split issue's sub-issues, their state, their pull requests or the split issue's comments): the split issue stays open, nothing is posted, the summary gives the reason, the next pass checks it again, and the other split issues are still checked in that pass.
- Posting the comment or closing fails: the split issue stays open, the summary gives the reason, and the next pass tries again. A split issue left open with a split closing comment that lists all its component sub-issues, and not closed after that comment, is closed without a second comment.
- The run's closing fails: the run goes on as today; the supervisor's next pass closes the split issue by the same rules, without a second comment when the run's comment was posted.

## Requirements

- **FR-SPLITCLOSE-001**: On each pass, the supervisor checks every open split issue, including one labelled `factory-hold`; it never changes a closed split issue, a request, or an issue that is not a split issue.
- **FR-SPLITCLOSE-002**: A component sub-issue counts as finished when it is closed, as completed or as not planned, whoever closed it; it counts as merged only when a merged pull request linked as closing it exists.
- **FR-SPLITCLOSE-003**: An open split issue whose every component sub-issue is finished, at least one of them merged, is closed by the supervisor's pass with a split closing comment, unless FR-SPLITCLOSE-007 keeps it open; the closing does not wait for a release.
- **FR-SPLITCLOSE-004**: A factory run that merges a component's pull request, after which every component sub-issue of its split issue is finished, closes the split issue in that run with the same split closing comment as FR-SPLITCLOSE-005, unless FR-SPLITCLOSE-007 keeps it open.
- **FR-SPLITCLOSE-005**: The split closing comment lists every component sub-issue in ascending number order with its number, title and `merged in #<pr>` (each merged pull request linked as closing it) or `closed without a merge`; its first line is `Every component of this change is merged.` only when every component is merged, and `Every component of this change is finished; <k> of <n> merged.` otherwise.
- **FR-SPLITCLOSE-006**: A split issue with an open component sub-issue stays open, gets no comment, and has no summary line about closing.
- **FR-SPLITCLOSE-007**: A split issue the owner reopened after the factory closed it stays open, with no comment and no summary line about closing, while every component sub-issue is listed in its latest split closing comment; once it has a component sub-issue not listed there, FR-SPLITCLOSE-003 to 006 apply again. A comment of an earlier factory version reading `Every component of this change is merged; the last one was #<n>.` counts as a split closing comment that lists every component sub-issue opened before it.
- **FR-SPLITCLOSE-008**: A split issue whose every component sub-issue is finished and none merged stays open, gets no comment, and has the summary line `#<n> split issue kept open, no component merged, waiting for the owner` on every pass.
- **FR-SPLITCLOSE-009**: The supervisor's summary has the line `#<n> split issue closed, <k> of <m> components merged` for each split issue it closed in the pass.
- **FR-SPLITCLOSE-010**: When any information needed to decide on a split issue is unreadable, it stays open with nothing posted in that pass, the summary has `#<n> split issue not checked, <reason>`, and the other split issues are still checked; a later pass checks it again.
- **FR-SPLITCLOSE-011**: When posting the split closing comment or closing the split issue fails, it stays open, the summary has `#<n> split issue not closed, <reason>`, and a later pass tries again; the factory never posts a second split closing comment that lists the same component sub-issues on one split issue, whether the first came from a run or from the supervisor.
- **FR-SPLITCLOSE-012**: Split issues that already met FR-SPLITCLOSE-003 when this change ships, and were never closed by the factory, are closed on the first supervisor pass after the update.
- **FR-SPLITCLOSE-013**: An issue stopped with `waiting-issue` on a split issue resumes, under the waiting-issue place rules, once the split issue is closed and a place is free, with no action from the owner.
- **FR-SPLITCLOSE-014**: `factory supervise --dry-run` prints the same summary lines as a real pass and posts and closes nothing on GitHub.
- **FR-SPLITCLOSE-015**: `docs/MONOREPOS.md`, section *What a change does*, says that the split issue closes once every component is finished and at least one merged, also when the owner merged the last one by hand; that a component closed without a merge counts as finished and is listed as such; that with none merged it stays open and waits for the owner; and that a reopened split issue stays open until it has a new sub-issue and all are finished again.
- **FR-SPLITCLOSE-016**: `docs/OPERATING.md` says that the owner does not close the split issue after merging the last component by hand, gives the four summary lines of FR-SPLITCLOSE-008 to 011, and says what to do about `waiting for the owner`: close the split issue by hand when the change is abandoned, or reopen or add a component sub-issue to build it.
- **FR-SPLITCLOSE-017**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, gives the supervisor's rule for closing split issues (FR-SPLITCLOSE-003, 007, 008).
- **FR-SPLITCLOSE-018**: `docs/GLOSSARY.md` defines "split issue" as in this specification.
- **FR-SPLITCLOSE-019**: A `changelog.d/` fragment lists the fix "A split issue closes once its components are finished, also when the owner merged the last one by hand." and, under `### Optional notes`, says that split issues already stuck close on the first supervisor pass after the update.

## Acceptance criteria

- Three components, two merged by the factory and the last merged by the owner by hand → the next pass closes the split issue; the comment starts `Every component of this change is merged.` and lists three components with their pull requests; summary `#<n> split issue closed, 3 of 3 components merged`.
- An issue stopped with `waiting-issue` on that split issue, with a free place → it resumes.
- Three components, two merged and one closed as not planned → the split issue closes; the comment starts `Every component of this change is finished; 2 of 3 merged.` and lists one `closed without a merge`.
- Two components, both closed as not planned → the split issue stays open; two passes give two lines `#<n> split issue kept open, no component merged, waiting for the owner` and no comment.
- Two components, one merged and one open → the split issue stays open, no comment, no summary line about it.
- The owner reopens a split issue the factory closed → the next pass leaves it open with no comment; a new sub-issue is added and merged → the next pass closes it with a new comment listing it.
- A split issue closed by an earlier version with `Every component of this change is merged; the last one was #<n>.`, reopened by the owner, no new sub-issue → stays open.
- A split issue labelled `factory-hold` with every component merged → it closes.
- The sub-issues of one split issue cannot be read → it stays open, the summary has `#<n> split issue not checked, <reason>`, and another finished split issue is closed in the same pass.
- The comment is posted but the closing fails → summary `#<n> split issue not closed, <reason>`; the next pass closes it without a second comment.
- A factory run merges the last component after another was closed as not planned → the run closes the split issue; its comment does not say that every component is merged.
- A split issue finished before the update, still open → closed on the first pass after it.
- `factory supervise --dry-run` with a finished split issue → prints `#<n> split issue closed, …`; the split issue stays open with no comment.
- A request or a use case whose sub-issues are all closed, not split by component → this change does not close it.
