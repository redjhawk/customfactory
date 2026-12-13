# UC-AIREQ-001: A follow-up or split sub-issue of an open request stays in that request

**Covers:** FR-AIREQ-001, FR-AIREQ-004, FR-AIREQ-009

## Actor

Factory (triage and split stages); the owner reads the result.

## Preconditions

- Request #89 is open and has a use case in development.
- The issue in development belongs to #89 (directly or through parent issues).

## Main flow

1. The triage finds a follow-up of the use case in development.
2. The factory opens it as a `type:technical` sub-issue of the use case, with no priority label.
3. No AI request is opened.
4. The follow-up counts for #89 and is queued with #89's priority.

## Alternative and error flows

- **1a. A split:** when the use case is split, each split sub-issue is opened as a sub-issue of the issue it splits, with no priority label and no AI request. It belongs to the request of that issue.
- **2a. The sub-issue link fails:** it is logged, as for any sub-issue; the follow-up body says `Part of #<parent>`.

## Postconditions

- No priority label was added to any issue.
- No `type:ai-request` issue was opened.
