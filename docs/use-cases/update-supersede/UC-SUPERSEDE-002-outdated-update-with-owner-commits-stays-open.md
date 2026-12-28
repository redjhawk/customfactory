# UC-SUPERSEDE-002 An outdated update that holds the owner's commits stays open

**Covers:** FR-SUPERSEDE-002, FR-SUPERSEDE-003, FR-SUPERSEDE-004, FR-SUPERSEDE-005, FR-SUPERSEDE-006

## Actor

Update workflow; the owner reads the new notice.

## Preconditions

- The update pull request of v1.3.3 is open and holds a commit that is not a factory update commit (the owner's work on files to merge by hand or upgrade notes); its notice is open.
- v1.3.4 is released and its update is not open yet.

## Main flow

1. The workflow runs for v1.3.4 and opens its pull request and notice.
2. It finds the v1.3.3 pull request and sees a commit that is not a factory update commit.
3. It leaves the v1.3.3 pull request and its notice open, without a comment.
4. It writes in the v1.3.4 notice the line `#<v1.3.3 PR> holds your changes: carry them over to this branch or close it`.
5. The owner reads the notice, carries the commits over to the v1.3.4 branch or closes the old pull request.

## Alternative and error flows

- **A1, mixed set:** v1.3.2 holds only factory commits and v1.3.3 holds the owner's commits. v1.3.2 and its notice are closed and commented; v1.3.3 stays open and is named in the notice.
- **A2, later run:** the workflow runs again for v1.3.4 after the owner closed the v1.3.3 pull request. The refreshed notice no longer has the line. If the owner left it open, the line is written again.
- **A3, several kept:** the notice has one line per kept pull request.

## Postconditions

- Kept pull requests and their notices are open and uncommented; no branch is deleted.
- The new notice has one "holds your changes" line per kept pull request, and none when none was kept.
