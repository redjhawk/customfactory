# UC-FOCUSWAIT-005: Learn the focus rules from the documentation

**Covers:** FR-FOCUSWAIT-009

## Actor

Owner, or a maintainer reading the supervisor.

## Preconditions

- The change is released; the documentation is up to date.

## Main flow

1. The owner opens `core/docs/WORKFLOW.md`, section *One request at a time*.
2. It says the focus passes to the next request while every open issue of the request in focus waits for a person, and comes back as soon as that request has work again (by the existing focus order).
3. It shows the summary line `request #118 waits for the owner (#196, #193, #134); next: request #122`.
4. The maintainer reads the header comment of `core/bin/supervisor.mjs` and finds the same rule.
5. The owner reads the release notes: the `changelog.d/` fragment says the queue no longer stands still while the request in focus only waits for the owner.

## Alternative and error flows

- **2a. The owner wants no focus at all:** the section still says `FACTORY_QUEUE_BY_REQUEST=off` means no focus.

## Postconditions

- The owner can tell from the documentation why a request's work was launched while another request was first.
