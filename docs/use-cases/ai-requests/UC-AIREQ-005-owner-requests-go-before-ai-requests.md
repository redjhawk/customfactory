# UC-AIREQ-005: Owner requests go before AI requests of the same priority

**Covers:** FR-AIREQ-010, FR-AIREQ-012, FR-AIREQ-013

## Actor

Supervisor, for the owner.

## Preconditions

- Owner request #118 `priority:should` and AI request #131 `priority:should`, each with a ready candidate.
- Nothing is in the factory.
- No base bug is open.

## Main flow

1. The supervisor chooses the request in focus: highest priority first, and at the same priority an owner request before an AI request, whatever their numbers. #118 is in focus.
2. It orders the candidates: by request priority, then owner requests' candidates before AI requests', then the place in the sub-issue list, the ranking agent's order and age. The ranking agent never moves a candidate ahead of one that comes before it.
3. It launches #118's candidate.
4. #131's work is listed `request #118 comes first`.

## Alternative and error flows

- **1a. The AI request has a higher priority than the owner request:** it is chosen first; priority comes before the owner/AI rule.
- **1b. Both are owner requests or both AI requests:** the lowest number is chosen.
- **3a. An issue of #131 is already in the factory:** #131 keeps the focus, as for any request.

## Postconditions

- Candidates of no request still come after every candidate of a request.
