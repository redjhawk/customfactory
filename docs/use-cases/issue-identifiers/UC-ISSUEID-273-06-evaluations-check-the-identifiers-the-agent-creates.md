# UC-ISSUEID-273-06: Evaluations check the identifiers the agent creates

**Covers:** FR-ISSUEID-011

## Actor

Maintainer of the factory, running the evaluations of the spec, use case and technical specification stages.

## Preconditions

- The evaluation fixture has existing sequential identifiers and an issue with a known number.

## Main flow

1. The maintainer runs the evaluation of a stage.
2. The agent writes its specification, use cases or technical specification.
3. The evaluation checks that each new identifier is issue-numbered with the evaluated issue's number.
4. It checks that every identifier of the fixture is still there with its number and meaning.
5. The evaluation passes.

## Alternative and error flows

- **3a. The agent numbers a new identifier sequentially or with another number:** the evaluation fails.
- **4a. The agent renumbers or drops an existing identifier:** the evaluation fails.

## Postconditions

- Prompt changes that lose the rule are caught by the evaluations.
