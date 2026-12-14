# UC-REQPREP-001: The owner sets the priority of the request

**Covers:** FR-REQPREP-001, FR-REQPREP-002, FR-REQPREP-003

## Actor

Owner, running `/factory-request`.

## Preconditions

- The factory is installed in the project; `gh` is authenticated.
- The owner described a need and the session reached the point of asking about priority.

## Main flow

1. The skill asks the priority of the request, in one message, with the options `must`, `should`, `could` and `wont` and its recommended level with the reason.
2. The owner answers `should`.
3. The skill shows the final issues; the request states its priority `should`.
4. The owner approves.
5. The skill creates the request with the label `priority:should` (creating the label first if it is missing; an existing label is left as it is).
6. The skill creates the use cases of the request with no priority label.
7. The skill reports the created issues.

## Alternative and error flows

- **2a. The owner answers "yes":** the recommended level is chosen.
- **5a. The skill cannot add the label to the request:** it creates the request and the use cases anyway and says in its report which label to add by hand.
- **5b. The label exists in another colour:** it is used as is, not changed.

## Postconditions

- The request carries exactly one priority label, the owner's choice.
- No use case carries a priority label.
