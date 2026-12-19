# UC-AIREQ-011: A failed creation of an AI request is not retried

**Covers:** FR-AIREQ-022, FR-AIREQ-023

## Actor

Factory; the owner reads the result.

## Preconditions

- The factory opens an AI request: for a follow-up of a loose issue (UC-AIREQ-002) or for a base bug (UC-AIREQ-003).
- The priority label of the request (for example `priority:should`) exists in the repository.
- GitHub fails the creation of the issue, for example with a timeout or a 5xx, possibly after it has created the issue.

## Main flow

1. The factory makes sure the priority label exists.
2. It asks GitHub to create the AI request once, with `type:ai-request` and the priority label.
3. The creation fails.
4. The factory does not ask again, with or without the priority label.
5. It reports the AI request as not opened: for a follow-up, it records the failure in the change's follow-ups file and the run goes on; for a base bug, the run stops saying the AI request could not be opened.

## Alternative and error flows

- **1a. The existence of the priority label cannot be read:** the factory treats it as existing and asks once with the label; a failure is handled as in steps 4 and 5.
- **3a. GitHub had created the issue before it failed:** the factory opens no second AI request, so no AI request without a priority label appears next to it. The one GitHub created keeps its labels.
- **5a. A rerun after a base bug failure:** the factory reuses an empty AI request as in UC-AIREQ-008.

## Postconditions

- At most one AI request was created by the attempt, and it has the priority label.
- No AI request exists without a priority label because of the failure, so none is gated as `no priority` and the summary does not say `set by the owner` for an owner who did nothing.
