# UC-OWNERWAIT-005: Preview the waits with `--dry-run`, and see them without the request queue

**Covers:** FR-OWNERWAIT-006, FR-OWNERWAIT-007, FR-OWNERWAIT-008, FR-OWNERWAIT-011

## Actor

Owner.

## Preconditions

- `factory-hold` is on unlaunched #242, which stopped #228 of request #140 (in focus) waits for; request #150 has a ready use case #155.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The summary has `#228 waits for #242: label factory-hold` and `request #140 waits for the owner (#228); next: request #150`.
3. The plan says it would launch #155.
4. Nothing is launched, labelled or commented on.
5. The owner removes the label and runs the command again: the plan names #242 as next and the cause line is gone.

## Alternative and error flows

- **1a. `FACTORY_QUEUE_BY_REQUEST=off`:** there is no request in focus and no `waits for the owner` line; the order is by priority; `#228 waits for #242: label factory-hold` (and the circular-wait lines) are still written.
- **2a. A circular wait:** the line is `#12, #15 wait for each other`.

## Postconditions

- The real supervisor writes the same lines on each pass. No issue was changed by the preview.
