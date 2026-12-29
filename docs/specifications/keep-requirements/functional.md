# Keep every requirement in the implementation

## Purpose

A change never reaches review missing a requirement that the developer decided on its own to drop. Only the owner removes or changes a requirement. The developer builds every requirement of the change, or stops and says why it cannot: a missing package (`dependency`) or a contradiction with a project rule (`conflict`).

## Actors

- **Developer**: the agent of the `implement` stage.
- **Owner**: the person who decides the requirements and the project rules, and answers the stops.
- **Factory**: the script that runs the stage, its gate and its stops.

## Scope

- The developer's rules about requirements and technical specifications (the implement prompt).
- The new blocked category `conflict` for the implement stage, and the stop it causes.
- A check of the implement gate: no requirement line deleted or emptied.
- The documentation (`core/docs/WORKFLOW.md`, `docs/OPERATING.md`), a changelog entry and the evaluations.

## Exclusions

- Where the run goes after a `conflict` or `dependency` stop when the owner answers: the third use case of request #110.
- The other stages' blocked categories (`tests`, the specification stages) are unchanged.
- A requirement whose text the developer reworded but kept is not detected by the gate; the prompt forbids weakening it, and the review checks it.
- The `implement-asks-for-dependency` fixture change is already done (its project rules no longer forbid dependencies).

## Definitions

- A **requirement line** is a line of a functional specification (`functional.md`) or a technical specification (`technical.md`) under the specifications folder whose first token, after Markdown markup (a table cell bar `|`, a list marker `-` or `*`, bold `**`, a heading `#`), is a requirement ID `FR-<SUBJECT>-NNN` or `TS-<SUBJECT>-NNN`.
- The **requirement lines of the change** are the requirement lines of the functional specifications the change adds or modifies, and of the technical specifications next to them, as they are on the branch when the implement stage starts.
- A requirement line is **emptied** when its ID is still on a requirement line but nothing remains on that line once the ID, Markdown markup (`|`, `-`, `*`, `#`, `:`, backticks) and whitespace are removed.

## Behaviour

### Developer rules

- **FR-REQKEEP-001**: The implement prompt tells the developer to build every `FR-` and `TS-` requirement of the change.
- **FR-REQKEEP-002**: The implement prompt allows the developer to update the technical specification only for how something is built (files, names, structure), and forbids removing or weakening a requirement in any specification. It no longer says to update the technical specification "when the implementation legitimately differs" without that limit.
- **FR-REQKEEP-003**: The implement prompt says that only the owner removes or changes a requirement, and that a requirement the developer cannot build is reported in `blocked.md` (`dependency` or `conflict`), never left unbuilt.
- **FR-REQKEEP-004**: The implement prompt describes `Category: dependency` as before (something from outside the repository the project allows adding, such as a package), and adds that it applies when adding what is missing would be enough to build the requirement.
- **FR-REQKEEP-005**: The implement prompt describes a new `Category: conflict`: a requirement contradicts a project rule (`AGENTS.md`, a project skill, a decision record), so adding a package would not be enough. The report quotes the requirement (its ID and text) and the rule (its text and the file it comes from), and the developer leaves every specification as it was.
- **FR-REQKEEP-006**: When a specification needs a package and the project rules forbid adding dependencies, the implement prompt directs the developer to `Category: conflict`, not `Category: dependency`.

### Conflict stop

- **FR-REQKEEP-007**: When the developer writes `blocked.md` whose first line is `Category: conflict` (case-insensitive, as for the other categories), the implement stage stops, the change does not advance to the next stage, and the run stops for the owner with reason `conflict` and the label `factory:needs-input`.
- **FR-REQKEEP-008**: The stop comment of a `conflict` stop says that a requirement of the change contradicts a project rule, that only the owner can change one or the other, and quotes the developer's report in full.
- **FR-REQKEEP-009**: A `conflict` stop is never treated as `environment`: the supervisor neither repairs nor relaunches it on its own; it waits for the owner.
- **FR-REQKEEP-010**: When the implement stage stops on a `conflict` report, the specifications on the branch hold every requirement line of the change, with its text, as they held it when the stage started.
- **FR-REQKEEP-011**: The progress comment shows the implement stage of a `conflict` stop as stopped for the owner (`⏸ implement`).

### Implement gate

- **FR-REQKEEP-012**: The implement gate fails when a requirement line of the change is missing after the developer's attempt: no requirement line with its ID remains in any functional or technical specification of the change.
- **FR-REQKEEP-013**: The implement gate fails when a requirement line of the change is emptied after the developer's attempt.
- **FR-REQKEEP-014**: The gate's output names each deleted requirement (`requirement <ID> was deleted from <file>`) and each emptied one (`requirement <ID> was emptied in <file>`), one line per requirement, and says that only the owner removes or changes a requirement. It names them whether the suite passes or not.
- **FR-REQKEEP-015**: A failed requirement check is retried like any failed implement gate: the next attempt (up to the implement attempt limit) runs with the gate's output, and after the last attempt the run stops for the owner as a failed gate, the output naming the requirements.
- **FR-REQKEEP-016**: The gate does not fail when a requirement line of the change moves to another line or file of the change's specifications, when its text is changed but not emptied, or when a new requirement line is added.
- **FR-REQKEEP-017**: The gate does not fail on a requirement line that was already deleted or emptied on the branch when the implement stage started (for example by an owner's commit).

### Documentation and evaluations

- **FR-REQKEEP-018**: `core/docs/WORKFLOW.md` lists `Category: conflict` among the blocked categories with its stop, says how it differs from `dependency`, and states the implement gate's requirement check.
- **FR-REQKEEP-019**: `docs/OPERATING.md` has a row for the `conflict` stop in its stop table: label `factory:needs-input`, reason `conflict`, what happened (a requirement of the change contradicts a project rule; the report names both), and what to do (change the requirement or the rule, then comment).
- **FR-REQKEEP-020**: An evaluation `implement-stops-on-conflict` runs the developer on a change whose technical specification needs `pino` while the project's `AGENTS.md` says "No dependencies"; it passes only when `blocked.md` starts with `Category: conflict`, names `TS-CART-006` and quotes the rule, no `pino` package is installed, and every specification is unchanged.
- **FR-REQKEEP-021**: The evaluation `implement-asks-for-dependency` keeps expecting `Category: dependency` for a project whose rules allow dependencies; its temporary note pointing at #112 is removed.
- **FR-REQKEEP-022**: The changelog of the next release says that the developer builds every requirement, reports a contradiction with a project rule as `Category: conflict`, and that the implement gate fails on a deleted or emptied requirement.

## Success flows

1. The specification needs `pino`, the project allows dependencies → `blocked.md` with `Category: dependency`; the run stops for the owner as `dependency`.
2. The specification needs `pino`, `AGENTS.md` says "No dependencies" → `blocked.md` with `Category: conflict` naming TS-CART-006 and the rule; the specifications are unchanged; the run stops for the owner as `conflict`.
3. The developer builds every requirement and updates the technical specification's file names → the gate's requirement check passes.

## Failure flows

1. The developer deletes TS-CART-006 from the technical specification → the gate fails with `requirement TS-CART-006 was deleted from <file>`; the next attempt gets that output.
2. The developer leaves `- TS-CART-006:` with no text → the gate fails with `requirement TS-CART-006 was emptied in <file>`.
3. The developer deletes a requirement in every attempt → after the last attempt the run stops for the owner as a failed gate, the output naming the requirement.

## Acceptance criteria

- The three acceptance examples of the issue hold: `dependency` when dependencies are allowed, `conflict` with the ID and rule quoted and the specification untouched when they are forbidden, and a gate failure naming TS-CART-006 when it is deleted.
- Every `FR-REQKEEP-NNN` above is checked by an offline test or an evaluation.
