# UC-REPAIRCOMP-004 The owner merges a one-way repair and the issue resumes once

**Covers:** FR-REPAIRCOMP-013, FR-REPAIRCOMP-014, FR-REPAIRCOMP-015, FR-REPAIRCOMP-016

## Actor

Owner; supervisor.

## Preconditions

- A one-way repair's pull request is open and the issue is `factory:needs-human` (UC-REPAIRCOMP-003).

## Main flow

1. While the pull request is open, the supervisor's passes neither relaunch nor repair the issue.
2. The owner reviews and merges the pull request.
3. At its next pass, the supervisor finds the issue still stopped on that repair and relaunches it at the stage and round where it stopped, with the same relaunch comment as after a merged repair. No owner comment is needed.
4. At the passes after, the supervisor does not relaunch the issue again for the same pull request.

## Alternative and error flows

- **A1, the owner resumed the issue by a comment before merging:** the issue was already relaunched by that comment; the later merge relaunches nothing.
- **A2, the owner closes the pull request without merging (UC-REPAIRCOMP-005):** no relaunch.

## Postconditions

- The issue runs again from the stage where it stopped, launched exactly once for that pull request.
