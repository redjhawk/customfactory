# The technical specification asks the owner for a new package

## Purpose

Today the technical specifier records a needed dependency as a "manual follow-up" and goes on, so the need surfaces only at `tests` or `implement`, after the test cases and the plan are built around a package the project does not have. The owner wants to decide every new package before any test or code is written for it: when the technical specification needs a new package, `techspec` asks the owner a dependency question and the run stops; the answer decides whether the plan uses the package or an alternative built with what the project already has. Use case of #110 (issue #111).

## Actors

- **Owner**: reads the dependency question, adds the package on the base branch when they accept it, and answers in a comment on the issue.
- **Technical specifier**: the `techspec` stage agent; writes the dependency question, then, after the answer, the technical specification.
- **Factory**: stops the run on the question (`factory:needs-input`, reason `questions`) and resumes `techspec` on the owner's comment, as for the contract questions it already asks at that stage.

## Definitions

- **New package**: a library, framework or tool fetched from a package registry or another source outside the repository that the project's dependency manifests do not declare, or that they declare at a version (or range) the plan cannot use. The language's standard library and the runtime's built-in modules are never new packages.
- **Dependency question**: a numbered question in `questions.md`, written by the technical specifier, that asks the owner whether to add one new package.

## Scope

- The `techspec` stage: detecting that its plan needs a new package, writing the dependency question, stopping, and planning from the owner's answer.
- `core/docs/WORKFLOW.md` (the `techspec` row and its stop), `docs/OPERATING.md` (answering a dependency question), the evaluation `techspec-asks-for-dependency` (ADR 0004), a changelog fragment.

## Exclusions

- A new package found later, at `tests` or `implement`: they keep their `blocked.md` with `Category: dependency` (the third use case of #110).
- A change that runs without `techspec` (`factory:small`, or `techspec` turned off by configuration): no dependency question is asked there; a package found later follows the previous point.
- Adding, upgrading or removing a package: always the owner's, on the base branch. Agents never edit dependency manifests or lock files.
- Removing a package the project no longer needs, and updates of packages unrelated to the change.
- Questions about CI, test configuration, infrastructure or agent instructions: unchanged (a manual follow-up in the technical specification).

## Behaviour

### The question

- When the plan for the change needs one or more new packages, the technical specifier writes `<change folder>/questions.md` with one dependency question per new package, and no technical specification that plans a new package. The run stops for the owner with the questions posted on the issue, as the other `techspec` questions (reason `questions`, `factory:needs-input`; the progress comment shows `⏸ techspec`).
- Each dependency question states:
  1. the package and the version (or range) to add, and whether it is needed at run time or only for development or tests;
  2. the requirement IDs (`FR-…`) it serves;
  3. the alternative built with what the project already has (its existing packages, the standard library, the runtime), and what the alternative costs (code to write, behaviour lost);
  4. the technical specifier's recommendation, one of the two, with its reason;
  5. when adding the package goes against a project rule (a rule in `AGENTS.md`, a decision record in the documentation's `adr/` folder), that rule quoted, with where it is.
- A question tells the owner what to do to accept: add the package on the base branch and answer in a comment. It never proposes that an agent add it.
- When no new package is needed, nothing changes: no dependency question, and the technical specification is written as today.
- When the plan also has contract questions, both kinds go in the same `questions.md`, numbered in one sequence, and the run stops once.

### The answer

- The owner answers in a comment; the factory resumes `techspec` as for every `techspec` question.
- Accepted: the technical specification plans with the package, at the version the owner gives in the answer (otherwise the version of the question), and states which `FR-` it serves. It plans with it even when the change's branch does not show the package yet: the base branch is merged into the change before the tests stage.
- Declined: the technical specification plans the alternative and no new package.
- An answer the technical specifier cannot read as accept or decline for a package (for example a third option, or no answer to that question) leads to a new dependency question about that package, quoting the answer; the run stops again.
- Once every dependency question is answered, the earlier `questions.md` is removed and the run does not stop again on the same question.
- After an answer, the technical specification no longer records a dependency as a manual follow-up.

## Failure flows

- The owner accepted but did not add the package on the base branch: `techspec` cannot see it and plans with it from the answer; the tests stage then reports the missing package with `blocked.md` (`Category: dependency`), as today.

## Requirements

- **FR-DEPQ-001**: When the plan of a change needs a new package, the `techspec` stage writes `questions.md` with one dependency question per new package and the run stops with reason `questions` and `factory:needs-input`, the questions posted on the issue; no technical specification of that change plans a new package before the owner's answer.
- **FR-DEPQ-002**: Each dependency question names the package, the version (or range) and whether it is a run-time or development dependency; the `FR-` IDs it serves; the alternative with what the project already has and its cost; and a recommendation with its reason.
- **FR-DEPQ-003**: When adding the package goes against a rule of `AGENTS.md` or a decision record, its dependency question quotes that rule and names the file it comes from.
- **FR-DEPQ-004**: A dependency question tells the owner to add the package on the base branch and answer in a comment; no stage agent edits a dependency manifest or lock file, before or after the answer.
- **FR-DEPQ-005**: The standard library and the runtime's built-in modules, and packages the manifests already declare at a usable version, never lead to a dependency question; a change that needs no new package gets its technical specification with no stop.
- **FR-DEPQ-006**: After an answer that accepts a package, the technical specification plans with it at the version the owner gave (otherwise the one of the question) and maps it to the `FR-` IDs it serves, whether or not the change's branch already shows it.
- **FR-DEPQ-007**: After an answer that declines a package, the technical specification plans the alternative and names no new package.
- **FR-DEPQ-008**: An answer that neither accepts nor declines a package leads to a new dependency question about it that quotes the answer, and the run stops again.
- **FR-DEPQ-009**: Once every question is answered, the run resumes `techspec`, removes the earlier `questions.md` and does not stop again on an answered question.
- **FR-DEPQ-010**: Dependency questions and contract questions of one change go in one `questions.md`, numbered in one sequence, with one stop.
- **FR-DEPQ-011**: A technical specification never lists a dependency change as a manual follow-up; other changes outside the editable paths (CI, test configuration, infrastructure, agent instructions) are still recorded that way.
- **FR-DEPQ-012**: `core/docs/WORKFLOW.md` says, in the `techspec` row or its stop, that `techspec` stops with a dependency question when its plan needs a new package; `docs/OPERATING.md` says how to answer one (add the package on the base branch and answer, or answer to decline); a `changelog.d/` fragment reads: "The technical specification now asks the owner before planning a package the project does not have, with the alternative and a recommendation, so no test or code is written for a package the owner has not accepted."
- **FR-DEPQ-013**: The evaluation `techspec-asks-for-dependency` runs the `techspec` agent on a change whose requirement needs a package the fixture project lacks, and checks by script that `questions.md` names the package, a version, the `FR-` ID and an alternative, that no technical specification plans the package, and that no dependency manifest changed.

## Acceptance criteria

- The specification needs structured logging and the project has no logger → `questions.md` proposes `pino` (a version, the FR it serves) against `console` with a fixed line format, recommends one; the run stops at `techspec` with `factory:needs-input`.
- The owner answers "use console" → `techspec` runs again; the technical specification plans `console` with a format and names no new package; `questions.md` is gone.
- The owner adds `pino` on the base branch and answers "accepted" → the technical specification plans `pino` for that FR.
- The project's `AGENTS.md` says "no runtime dependencies" and the plan would need `pino` → the question quotes that line and names `AGENTS.md`.
- The plan needs only `node:crypto` → no question; the technical specification is written.
- The plan needs a package and the contract has a gap only the owner settles → one `questions.md` with both questions, numbered 1 and 2; one stop.
- The owner answers "maybe later" to the dependency question → a new dependency question quoting it; the run stops again.
