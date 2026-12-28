# UC-DEPQ-001: The plan needs a new package and the run stops with a question

**Covers:** FR-DEPQ-001, FR-DEPQ-002, FR-DEPQ-004

## Actor

Owner (reads and answers); technical specifier (the `techspec` stage agent).

## Preconditions

- A change reaches `techspec`.
- A requirement of the change needs a package that the project's dependency manifests do not declare, or declare at a version the plan cannot use (for example structured logging, with no logger in the project).

## Main flow

1. The technical specifier reads the specification and the project's manifests and finds the package it would need.
2. It writes `<change folder>/questions.md` with one dependency question for the package, and no technical specification that plans it.
3. The question names the package, the version (or range) and whether it is a run-time or development dependency (for example `pino` ^9, run time).
4. It names the `FR-` IDs the package serves.
5. It describes the alternative built with what the project already has (for example `console` with a fixed line format) and what it costs.
6. It gives a recommendation, one of the two, with its reason.
7. It tells the owner to accept by adding the package on the base branch and answering in a comment, or to decline by answering.
8. The run stops with reason `questions` and `factory:needs-input`; the questions are posted on the issue and the progress comment shows `⏸ techspec`.
9. The owner reads the question on the issue.

## Alternative and error flows

- **1a. Several new packages:** `questions.md` holds one dependency question per package; the run stops once.
- **2a. No agent edits a manifest:** neither the technical specifier nor any later stage edits a dependency manifest or lock file, before or after the answer.

## Postconditions

- No test or code has been written for the package.
- The run waits for the owner's answer.

## Documentation changed

`core/docs/WORKFLOW.md`, `docs/OPERATING.md` (see UC-DEPQ-009).
