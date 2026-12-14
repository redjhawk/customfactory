# UC-AIREQ-008: A rerun reuses the AI request of a base bug whose creation failed

**Covers:** FR-AIREQ-005, FR-AIREQ-018, FR-AIREQ-019

## Actor

Factory; the owner reads the result.

## Preconditions

- The tests fail on the base branch during a run, no `base-bug` issue is open.
- On the first attempt the factory opened the base bug's AI request (`type:ai-request`, `priority:must` set by the factory) but could not open the base bug. The run stopped; the AI request is open, with no `Work: #N` line in its body and no sub-issue.

## Main flow

1. The run is launched again (resumed or rerun) and finds the base branch still failing.
2. The factory finds no open `base-bug` issue and an empty base-bug AI request: open, `type:ai-request`, factory priority `must`, no `Work: #N` line, no sub-issue. If several exist, it takes the lowest-numbered.
3. It opens no new AI request. It opens the base bug as a sub-issue of that AI request, labelled `base-bug`, `type:technical` and the factory label.
4. It sets the AI request's title to the base bug's title and its body to name the base bug. The priority labels are not changed.
5. The run waits for the base bug to be closed, and the queue treats it as in UC-AIREQ-003.

## Alternative and error flows

- **2a. The only candidate has another factory priority, work named in its body, a sub-issue, or is closed:** it is not reused; the factory opens a new AI request as in UC-AIREQ-003.
- **2b. The owner changed the priority labels of the empty AI request:** the AI request is reused, and its labels stay as the owner set them.
- **3a. The base bug cannot be opened again:** the run stops as before; the AI request stays open and empty, and the next rerun reuses it again. No second AI request is opened.
- **2c. A `base-bug` issue is open:** the run waits for it; no base bug and no AI request is opened (UC-AIREQ-003, 0a).

## Postconditions

- Exactly one base bug and one AI request exist for the failure; the base bug is the work of the AI request that was opened first.
- The owner's queue has no empty `must` AI request left over from the failed attempt.
