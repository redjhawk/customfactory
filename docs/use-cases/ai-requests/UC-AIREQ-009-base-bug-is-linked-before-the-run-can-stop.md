# UC-AIREQ-009: A base bug is linked to its AI request before the run can stop

**Covers:** FR-AIREQ-003, FR-AIREQ-005, FR-AIREQ-011, FR-AIREQ-020

## Actor

Factory; the owner reads the queue.

## Preconditions

- The tests fail on the base branch during a run, no `base-bug` issue is open.
- The factory has opened (or, as in UC-AIREQ-008, reused) the AI request of the base bug and has just opened the base bug, labelled `base-bug` and `type:technical`.

## Main flow

1. Right after opening the base bug, the factory names it in its AI request's body (`Work: #N`) and makes it a sub-issue of that AI request.
2. No other edit of the base bug and no other step that can fail comes between its opening and this link.
3. The run goes on: it marks the change as waiting for the base bug and waits.
4. The supervisor sees the base bug as the work of an open AI request: it is a candidate that comes first (UC-AIREQ-003) and the AI request shows its work in the summary.

## Alternative and error flows

- **3a. A later GitHub write fails and the run stops** (for example marking the change as waiting): the base bug is already the sub-issue of its AI request and named in its body. The owner sees no loose base bug and no `must` AI request with no work.
- **3b. The run is launched again after 3a:** it finds the open `base-bug` issue and waits for it; it opens no base bug and no AI request (UC-AIREQ-003, 0a). The link already exists, so the rerun has nothing to repair.
- **1a. The AI request was reused** (UC-AIREQ-008): the link of step 1 is made the same way, and the later failure of 3a leaves the same result.
- **1b. The link itself cannot be made** (GitHub refuses the sub-issue link): logged as for any sub-issue link; the base bug body says `Part of #<AI request>`, and the run goes on.

## Postconditions

- The base bug is the sub-issue of its AI request and named in its body, whatever happens to the run afterwards.
- The base bug is ordered first in the queue and its AI request has work (FR-AIREQ-011).
