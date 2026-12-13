# UC-AIREQ-002: A follow-up of an issue under no open request becomes an AI request

**Covers:** FR-AIREQ-002, FR-AIREQ-005, FR-AIREQ-006, FR-AIREQ-007, FR-AIREQ-008, FR-AIREQ-009

## Actor

Factory (triage stage); the owner reads the result.

## Preconditions

- The issue in development belongs to no open request (a loose issue, or its request is closed or unreadable), as #67 closed with its follow-up #76.
- The triage has a follow-up to open, judged a bug, an improvement or documentation, or not judged.

## Main flow

1. The factory creates the labels `type:ai-request`, `priority:must`, `priority:should` and `priority:could` that are missing, and leaves existing ones unchanged.
2. It opens one issue labelled `type:ai-request` and one priority label: `priority:should` for a bug, `priority:could` for an improvement, documentation or a follow-up not judged.
3. The title is the follow-up's title. The body says the factory opened it, why (the review finding with its pull request and the issue it came from), the work issue, the priority given with its rule, and that the owner may change the label.
4. It opens the follow-up as a `type:technical` sub-issue of the AI request.
5. The AI request is now a request in the queue; its work waits for its turn.

## Alternative and error flows

- **0a. Resumed or repeated run:** the AI request already opened for this follow-up is reused; no second one is opened.
- **1a. A label cannot be created:** the issue is opened with the labels that exist; the summary shows the AI request as `no priority` if the priority label is missing.
- **2a. The AI request cannot be opened:** the failure is recorded in the change's follow-ups file, as for a follow-up issue that could not be opened, and the run goes on.
- **4a. The work cannot be opened:** reported as in 2a; the AI request stays open with no work and is never in focus.
- **4b. The sub-issue link fails:** logged; the work's body says `Part of #<AI request>`.

## Postconditions

- The AI request carries no factory label, no `base-bug` and no `type:technical`.
- The factory will not add, remove or change any priority label afterwards.
