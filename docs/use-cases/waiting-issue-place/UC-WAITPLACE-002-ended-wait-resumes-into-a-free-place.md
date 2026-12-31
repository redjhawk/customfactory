# UC-WAITPLACE-002: An issue whose wait has ended resumes into a free place

**Covers:** FR-WAITPLACE-004, FR-WAITPLACE-005, FR-WAITPLACE-006, FR-WAITPLACE-007, FR-WAITPLACE-008

## Actor

Supervisor.

## Preconditions

- `FACTORY_MAX_ACTIVE=1`.
- #20 (request priority `should`) and #21 (request priority `must`) were stopped waiting for #10, which is now closed. Nothing is running.
- New issues are ready in the queue, and #25 is due an update retry.

## Main flow

1. The supervisor counts one free place.
2. Among the issues whose wait has ended it orders by request priority (must, should, could, then none), then lowest number. The request in focus does not hold them back. #21 comes first.
3. It resumes #21 where it stopped; #21 now counts in development.
4. #20 gets no place: it is not resumed and not commented on, keeps its stop and its stage label, shows `free`, and the summary lists it as waiting for a place, naming #10.
5. No update retry and no new issue starts in this pass.
6. A later pass with a free place resumes #20 before any update retry or new issue.

## Alternative and error flows

- **1a. Place held by a running issue:** #10 is closed, #20 waited for it and #30 is running. #20 is listed as waiting for a place; when #30 ends, #20 is resumed before any new issue.
- **2a. Update retry competes:** one free place, #20 whose wait has ended and #25 due an update retry. #20 takes the place; #25 is listed as waiting for a place and is tried in a later pass.
- **2b. Free places left over:** after every issue whose wait has ended is resumed, remaining places go to update retries, then to new issues.

## Postconditions

- Resuming these issues never brings the number of issues in development above `FACTORY_MAX_ACTIVE`.
- An issue left without a place stays as it was until a pass has a place for it.
