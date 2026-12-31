# UC-AWAITED-001: The issue that stopped issues wait for is launched first

**Covers:** FR-AWAITED-001, FR-AWAITED-003, FR-AWAITED-004, FR-AWAITED-007, FR-AWAITED-012

## Actor

Supervisor (the owner reads the summary and the launch comment).

## Preconditions

- `FACTORY_MAX_ACTIVE=1`, one free place, nothing running.
- #229 is stopped with `waiting-issue` for #228, and #228 is stopped with `waiting-issue` for #151, with no owner comment after either stop.
- #151 is a split issue; its only open sub-issue #242 was never launched and belongs to another request than #228 and #229.
- Request #140 of #228 and #229 is in focus and has ready #230.
- Nothing holds #242: no `factory-hold`, its request has a launchable priority, it depends on no open issue, its author is trusted.

## Main flow

1. The supervisor starts a pass and finds the stopped waiting issues #229 and #228.
2. It follows the waits: #229 to #228, #228 to #151, and from the split issue #151 to its open sub-issue #242.
3. #242 was never in the factory, so it is an awaited issue; #228 and #229 are the issues waiting for it.
4. It does not hold #242 back for the request in focus, and places it before #230 in the order of the free places.
5. It launches #242 into the free place and comments on it that #228 and #229 wait for it.
6. #230 waits for a later place.
7. Once #242 is merged and closed, the issues that waited for it resume as issues whose wait has ended.

## Alternative and error flows

- **4a. Higher priority elsewhere:** #242's request is `priority:could` and #140 is `priority:must`. #242 is still launched first.
- **2a. Chain without a split issue:** #229 waits for #228, which waits for never-launched #243. #243 is awaited and launched first.

## Postconditions

- The stopped work is unlocked as early as possible, without a dispatch by hand.
- #242 holds a place like any launched issue.
