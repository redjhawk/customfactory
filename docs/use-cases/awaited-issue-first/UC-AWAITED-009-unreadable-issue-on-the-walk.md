# UC-AWAITED-009: An unreadable issue on the walk makes nothing behind it awaited

**Covers:** FR-AWAITED-014

## Actor

Supervisor.

## Preconditions

- The setting of UC-AWAITED-001, but the sub-issues of #151 (or the state of an issue on the walk) cannot be read in this pass.

## Main flow

1. The supervisor follows the waits and reaches the issue it cannot read.
2. The walk does not go on through it: #242, reached only through it, is not an awaited issue in this pass.
3. The rest of the pass goes on as before, with the request in focus and its ready #230.
4. In a later pass where the information can be read, #242 is awaited and launched as in UC-AWAITED-001.

## Alternative and error flows

- **2a. Other path:** #242 is also reached through a readable path. It is an awaited issue.

## Postconditions

- A read failure never stops the pass and never launches an issue by guess.
