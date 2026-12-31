# UC-SPLITCLOSE-005 Unfinished split issues and other issues are left alone

**Covers:** FR-SPLITCLOSE-001, FR-SPLITCLOSE-006

## Actor

Supervisor.

## Preconditions

- A split issue has two components: one merged, one open.
- A request, and a use case, have sub-issues that are all closed; the factory did not split them by component.
- A split issue is already closed.

## Main flow

1. On a pass, the supervisor checks the open split issues.
2. The split issue with an open component stays unchanged: no comment, no summary line about closing.
3. The request and the use case are not split issues; this feature does not close them or comment on them.
4. The closed split issue is not touched.

## Alternative and error flows

- **A1, the open component is merged or closed later:** a later pass applies UC-SPLITCLOSE-001, 003 or 004.

## Postconditions

- Only open split issues with every component finished are ever closed by this feature.
