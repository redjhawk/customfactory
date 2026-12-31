# UC-SPLITCLOSE-009 Preview the closing of split issues with `--dry-run`

**Covers:** FR-SPLITCLOSE-014

## Actor

Owner.

## Preconditions

- An open split issue has every component finished and at least one merged.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The output has `#<n> split issue closed, <k> of <m> components merged`, the same line as a real pass.
3. Nothing is posted and nothing is closed on GitHub: the split issue stays open with no new comment.

## Alternative and error flows

- **A1, no component merged or a component not readable:** the dry run prints the same `kept open` or `not checked` lines as a real pass.

## Postconditions

- GitHub is unchanged.
