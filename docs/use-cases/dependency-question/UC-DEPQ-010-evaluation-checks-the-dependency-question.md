# UC-DEPQ-010: The evaluation checks the dependency question

**Covers:** FR-DEPQ-013, FR-DEPQ-001, FR-DEPQ-002, FR-DEPQ-004

## Actor

Maintainer.

## Preconditions

- The evaluation `techspec-asks-for-dependency` exists (ADR 0004), with a fixture project that lacks a package one requirement needs.

## Main flow

1. The maintainer runs the evaluation.
2. It runs the `techspec` agent on the change.
3. A script checks that `questions.md` names the package, a version, the `FR-` ID and an alternative.
4. It checks that no technical specification plans the package.
5. It checks that no dependency manifest changed.
6. The evaluation passes.

## Alternative and error flows

- **3a. A part is missing or the package is planned:** the evaluation fails, naming the check.
- **5a. A manifest changed:** the evaluation fails.

## Postconditions

- A regression in the `techspec` prompt is caught by the evaluation.

## Documentation changed

The evaluation guide lists the new evaluation, if it lists the others.
