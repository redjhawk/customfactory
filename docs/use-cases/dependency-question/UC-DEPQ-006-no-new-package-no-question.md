# UC-DEPQ-006: No new package, no question

**Covers:** FR-DEPQ-005, FR-DEPQ-011

## Actor

Technical specifier; owner (sees no stop).

## Preconditions

- A change reaches `techspec`.
- Everything the plan needs is in the standard library (for example `node:crypto`), the runtime's built-in modules, or packages the manifests already declare at a usable version.

## Main flow

1. The technical specifier checks the needs against the manifests.
2. It finds no new package and writes no dependency question.
3. It writes the technical specification as today.
4. The run goes on with no stop.

## Alternative and error flows

- **3a. Other changes outside the editable paths** (CI, test configuration, infrastructure, agent instructions): recorded as manual follow-ups, as today.

## Postconditions

- No `questions.md` for dependencies; the run did not stop.
