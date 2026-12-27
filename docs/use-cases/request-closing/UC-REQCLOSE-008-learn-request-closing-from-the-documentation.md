# UC-REQCLOSE-008 Learn how requests close from the documentation

**Covers:** FR-REQCLOSE-014

## Actor

Owner; maintainer of a project that uses the factory.

## Preconditions

- The change is released.

## Main flow

1. The owner reads `docs/OPERATING.md`, section *Following a change*. It says that a request closes by itself once all its work is in a published release, with its version in a comment and a milestone.
2. The same section says how to list a release's requests: Issues → Milestones → `vX.Y.Z`.
3. A maintainer reads `core/docs/WORKFLOW.md`, section *Supervisor and repair*. It says the supervisor closes finished requests by these rules and that its summary lists them.
4. The release's changelog states that the supervisor closes a request once all its work is published, with a `Released in vX.Y.Z` comment and the milestone.

## Alternative and error flows

- **A1, the project tags releases its own way or never:** the documentation says a request closes with a comment naming no release when no release exists.

## Postconditions

- The owner can find a closed request's version and list a release's requests without reading the code.
