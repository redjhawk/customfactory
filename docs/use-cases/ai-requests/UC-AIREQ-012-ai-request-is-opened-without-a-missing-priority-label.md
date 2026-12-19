# UC-AIREQ-012: An AI request is opened without a priority label that does not exist

**Covers:** FR-AIREQ-022, FR-AIREQ-023

## Actor

Factory; the owner reads the result.

## Preconditions

- The factory opens an AI request (UC-AIREQ-002 or UC-AIREQ-003).
- The priority label of the request (for example `priority:could`) does not exist in the repository and the factory cannot create it.
- The factory can read the repository's labels.

## Main flow

1. The factory tries to create the priority label; GitHub refuses.
2. It reads the repository's labels and finds no such label.
3. It asks GitHub to create the AI request once, with the labels that exist (`type:ai-request`) and without the priority label.
4. The AI request is opened and the work goes on as the failure flows of the AI requests specification say.
5. The summary shows the AI request as `no priority`; the owner can set a priority label.

## Alternative and error flows

- **2a. The labels cannot be read:** the factory asks once with the priority label (UC-AIREQ-011, 1a).
- **3a. The creation fails:** it is not retried; the AI request is reported as not opened (UC-AIREQ-011).

## Postconditions

- The AI request was created by exactly one call to GitHub, without the priority label.
- The label is left out only because the repository has none, never because a creation failed.
