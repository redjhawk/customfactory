# UC-OWNERWAIT-006: Learn the waits that need the owner from the documentation

**Covers:** FR-OWNERWAIT-012, FR-OWNERWAIT-013, FR-OWNERWAIT-014, FR-OWNERWAIT-015

## Actor

Owner, or a maintainer reading the supervisor.

## Preconditions

- The change is released; the documentation is up to date.

## Main flow

1. The owner opens `core/docs/WORKFLOW.md`, section *One request at a time*. It says which waits count as waiting for the owner (an issue held, a circular wait) and shows `#228 waits for #242: label factory-hold` and `#12, #15 wait for each other`.
2. The maintainer reads the header comment of `core/bin/supervisor.mjs` that describes the focus and finds the same rule.
3. The owner opens `docs/OPERATING.md`: for a held issue, release it (remove the label or give its request a priority) or drop the waiting issue; for a circular wait, remove the wait on one of the issues.
4. The owner opens `docs/GLOSSARY.md`: **Issue that waits for a person** includes a stopped waiting issue whose wait reaches only held issues or a circular wait.
5. The release notes carry the `changelog.d/` fragment: the queue no longer stands still when the request in focus only waits for an issue the owner holds back, or for issues that wait for each other.

## Alternative and error flows

- **1a. The owner wants no focus at all:** the section still says `FACTORY_QUEUE_BY_REQUEST=off` means no focus.

## Postconditions

- The owner knows which decision is missing and how to give it.
