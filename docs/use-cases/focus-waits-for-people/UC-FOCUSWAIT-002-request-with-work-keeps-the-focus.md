# UC-FOCUSWAIT-002: A request with work keeps the focus

**Covers:** FR-FOCUSWAIT-003, FR-FOCUSWAIT-002

## Actor

Owner (Supervisor acts).

## Preconditions

- Request #118 (`priority:must`) has issues in the factory.
- Request #122 (`priority:must`) has a ready use case #145.

## Main flow

1. #118 has a ready use case #150, and its other issues wait for the owner.
2. The supervisor starts a pass. #118 has a candidate, so it keeps the focus.
3. It launches #150 and lists #145 as not launched, reason `request #118 comes first`.
4. The summary has no `waits for the owner` line for #118.

## Alternative and error flows

- **1a. #118 has only #129, which is running:** #118 keeps the focus; #145 stays held, `request #118 comes first`.
- **1b. #118 has only #160 waiting for base bug #170, and #170 is running:** #160 goes on without the owner; #118 keeps the focus and #145 stays held.
- **1c. #118 has only an issue waiting for a usage-limit relaunch, a crash retry or a repair:** the factory relaunches it on its own; #118 keeps the focus.
- **1d. #118 has only #160 waiting for base bug #170, and #170 gave up:** #118 waits for people; the focus moves (UC-FOCUSWAIT-001).
- **2a. The state of an issue of #118 cannot be read in this pass:** the issue counts as going on without the owner; #118 keeps the focus and nothing new is launched for another request.

## Postconditions

- Behaviour is as before this change: the request with work in the factory finishes it before another request starts.
