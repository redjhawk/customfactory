# UC-REQCLOSE-006 Unreadable information or an interrupted closing

**Covers:** FR-REQCLOSE-012

## Actor

Supervisor; owner.

## Preconditions

- Several open requests are finished.
- For one of them, GitHub cannot be read for its descendants, their pull requests, the releases, or whether a tag contains a commit; or posting its comment or setting its milestone fails.

## Main flow

1. On a pass, the supervisor cannot read what it needs for request X.
2. X stays open and nothing is posted on it in that pass.
3. The supervisor still checks and closes the other requests.
4. A later pass checks X again and closes it by the usual rules.

## Alternative and error flows

- **A1, the comment was posted but the milestone or closing failed:** X stays open. A later pass completes the milestone and closing without posting a second comment for the same version.

## Postconditions

- No request is closed on partial information, and no comment is duplicated.
