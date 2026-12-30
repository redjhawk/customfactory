# UC-UPDRETRY-004: Update retries take the free places before new issues

**Covers:** FR-UPDRETRY-009, FR-UPDRETRY-010, FR-UPDRETRY-011, FR-UPDRETRY-012

## Actor

Supervisor.

## Preconditions

- `FACTORY_MAX_ACTIVE=2`; one issue is in development.
- Three open issues were given up on with 1.4.0; 1.6.0 is installed.
- New issues are waiting in the queue.

## Main flow

1. The supervisor counts one free place.
2. Among the three eligible issues it picks the one whose request has the highest priority (must, then should, then could), then the lowest number. An issue whose request has none of these priorities, or no request, comes after them, by lowest number. The request in focus does not hold one back.
3. It resumes that issue (UC-UPDRETRY-001); the issue now counts as busy.
4. No new issue is launched in this pass, because eligible issues are left without a place.
5. The summary lists the other two as waiting for a place to try again after the update.
6. A later pass with a free place resumes the next one in the same order; when all three are resumed, new issues are launched again.

## Alternative and error flows

- **1a. No place is free:** nothing is resumed and no new issue is launched; the eligible issues stay eligible.

## Postconditions

- Update retries never exceed `FACTORY_MAX_ACTIVE`.
- A left-out issue stays eligible until a pass has a place for it.
