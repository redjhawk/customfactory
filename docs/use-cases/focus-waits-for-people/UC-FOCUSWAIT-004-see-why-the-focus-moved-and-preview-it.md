# UC-FOCUSWAIT-004: See why the focus moved, and preview it with `--dry-run`

**Covers:** FR-FOCUSWAIT-005, FR-FOCUSWAIT-007, FR-FOCUSWAIT-008

## Actor

Owner.

## Preconditions

- In a repository with two `priority:must` requests (#118, #122), every open use case of #118 is stopped for the owner (#196 with questions, #193 and #134 given up); #122 has a ready use case #145.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The queue lines are shown. The summary has `request #118 waits for the owner (#196, #193, #134); next: request #122`: every open issue of #118 in the factory, once, highest number first.
3. The plan says it would launch #145.
4. Nothing is launched, labelled or commented on.
5. The owner answers #196 and runs the command again: #196 is planned for resumption, and #118's use cases go before #122's for the next free place.

## Alternative and error flows

- **2a. Several requests wait for people:** one line per such request, each naming the request in focus of the pass.
- **2b. No other request takes the focus:** the line ends with `next: none`.
- **2c. A request is in focus and holds other requests' use cases:** they keep the reason `request #N comes first`, naming the request actually in focus.
- **1a. `FACTORY_QUEUE_BY_REQUEST=off`:** there is no request in focus and no `waits for the owner` line; the order is by priority only.

## Postconditions

- The real supervisor writes the same line in its summary on each pass.
- No issue was changed by the preview or by the focus moving.
