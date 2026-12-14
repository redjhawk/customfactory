# UC-REQPREP-008: The skill's evaluation checks the prepared request

**Covers:** FR-REQPREP-011

## Actor

Maintainer of the factory, running the evaluation of the `factory-request` skill.

## Preconditions

- The evaluation of the skill exists under `evals/`.

## Main flow

1. The maintainer runs the evaluation of `factory-request`.
2. The evaluation plays a session where the owner answers a priority.
3. It checks that the request carries exactly one priority label.
4. It checks that no use case carries a priority label.
5. It checks that every use case has a Documentation section before its Depends on section.
6. The maintainer reads the result.

## Alternative and error flows

- **5a. A use case lacks the section, or has it after Depends on:** the evaluation fails and names the use case.
- **3a. The request has two priority labels or none:** the evaluation fails.

## Postconditions

- A regression of the priority or the Documentation section shows in the evaluation.
