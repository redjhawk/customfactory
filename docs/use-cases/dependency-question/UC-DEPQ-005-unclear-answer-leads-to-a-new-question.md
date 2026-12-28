# UC-DEPQ-005: An unclear answer leads to a new dependency question

**Covers:** FR-DEPQ-008

## Actor

Owner; technical specifier.

## Preconditions

- The run is stopped on a dependency question.

## Main flow

1. The owner answers "maybe later", or proposes a third option, or leaves the question unanswered while answering others.
2. The factory resumes `techspec`.
3. The technical specifier cannot read the answer as accept or decline for the package.
4. It writes a new dependency question about that package, quoting the answer.
5. The run stops again with `factory:needs-input`.

## Alternative and error flows

- **3a. Other packages were answered clearly:** the plan keeps their answers; only the unclear package is asked again.

## Postconditions

- The run waits for a clear answer; no technical specification plans the package.
