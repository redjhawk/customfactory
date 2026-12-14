# UC-REQPREP-004: Launch the use cases the skill created

**Covers:** FR-REQPREP-007

## Actor

Owner.

## Preconditions

- `/factory-request` has just created a request and its use cases.

## Main flow

1. The skill's closing report says the supervisor's queue launches the use cases, by the request's priority.
2. The report says how to launch one by hand: dispatch the factory workflow with its number, or run `factory run <n>`.
3. The owner waits for the queue, or launches one use case by hand.

## Alternative and error flows

- **1a. The owner looks for a label to add:** the skill never mentions the factory label, `ai-dev` or `FACTORY_LABEL`; there is none to add.

## Postconditions

- The owner knows how the use cases start, without any factory label.
