# UC-SPLITCLOSE-007 Held and already stuck split issues are closed

**Covers:** FR-SPLITCLOSE-001, FR-SPLITCLOSE-003, FR-SPLITCLOSE-012

## Actor

Owner; supervisor.

## Preconditions

- The factory is updated to the version with this feature.
- A split issue labelled `factory-hold` has every component merged.
- A split issue is still open although all its components were finished and one merged before the update; the factory never closed it.

## Main flow

1. The first supervisor pass after the update checks every open split issue.
2. The split issue with `factory-hold` is closed with its split closing comment; the label does not prevent it.
3. The stuck split issue is closed too, with its split closing comment.
4. The summary has a `split issue closed` line for each.
5. The issues that waited for them resume under the waiting-issue rules.

## Alternative and error flows

- **A1, one of the two cannot be read:** it is reported as not checked and the other is still closed (UC-SPLITCLOSE-008).

## Postconditions

- No split issue that met the closing rule stays open after the first pass.
