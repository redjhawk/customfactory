# UC-OWNERWAIT-001: The focus passes on when the awaited issue is held

**Covers:** FR-OWNERWAIT-001, FR-OWNERWAIT-005, FR-OWNERWAIT-006

## Actor

Supervisor (the owner reads its summary).

## Preconditions

- Two requests, #140 in focus and #150. The only issue of #140 in the factory is #228, stopped and waiting for #242.
- #242 was never launched and is held: it carries `factory-hold`, or its request has no priority (or `priority:wont`, conflicting priorities, or an untrusted author).
- #150 has a ready use case #155. A place is free.

## Main flow

1. The supervisor starts a pass and follows the wait of #228 to #242 (through further stopped waiting issues and the open sub-issues of split issues).
2. #242 is held and nothing on the path goes on, so the wait cannot end without the owner: #228 counts as an issue that waits for a person.
3. Every issue of #140 in the factory waits for a person and #140 has no candidate, so the focus passes to #150.
4. The supervisor launches #155.
5. The summary has `#228 waits for #242: label factory-hold` (or the cause `no priority`, `priority won't`, `conflicting priority labels`, `label <name>`, `author not trusted`) and `request #140 waits for the owner (#228); next: request #150`.

## Alternative and error flows

- **1a. The chain is longer:** #228 waits for #230, stopped, which waits for #242 held. The line is `#228 waits for #242: <cause>`, and #230 has its own line.
- **1b. Several held issues are reached:** one line per waiting issue and held issue, waiting issue lowest first, then held issue lowest first.
- **3a. No other request has work:** the line ends with `next: none`.

## Postconditions

- No comment or label is added and nothing running is stopped.
