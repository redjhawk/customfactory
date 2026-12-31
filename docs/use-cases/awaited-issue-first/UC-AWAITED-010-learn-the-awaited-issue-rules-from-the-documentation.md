# UC-AWAITED-010: Learn the awaited issue rules from the documentation

**Covers:** FR-AWAITED-016, FR-AWAITED-017, FR-AWAITED-018, FR-AWAITED-019

## Actor

Owner, maintainer or agent reading the project.

## Preconditions

- The change is on the base branch.

## Main flow

1. The owner wonders why an issue of a request not in focus was launched first, and opens `docs/OPERATING.md`, *Giving it work*. It says that an issue that stopped issues wait for goes ahead of other work, also of another request or a lower priority, except when the owner holds it (`factory-hold`, its request's priority).
2. For the detail, they open `core/docs/WORKFLOW.md`, *Supervisor and repair*: the order of the free places, what an awaited issue is, how chains, split issues and dependencies are followed, and what still holds one back.
3. A maintainer reads the header comment of `core/bin/supervisor.mjs` and finds the same order and the term awaited issue.
4. The term is defined in `docs/GLOSSARY.md`.
5. The next release's changelog says that the supervisor launches first the issue that stopped issues wait for, following chains and the sub-issues of a split issue, also when it belongs to a request that is not in focus.

## Alternative and error flows

- **1a. Issue held:** the same section tells the owner that a hold or a priority is never overridden.

## Postconditions

- The rules are found in the documentation, the code header and the changelog, and they agree.
