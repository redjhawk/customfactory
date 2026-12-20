# UC-REQPREP-011: Offline tests check the interview rules on recorded transcripts

**Covers:** FR-REQPREP-016

## Actor

Maintainer of the factory, running the offline tests (`tests/run.sh`).

## Preconditions

- Recorded transcripts exist for the offline tests: one conforming and one for each way to break the rules.

## Main flow

1. The maintainer runs the offline tests.
2. The tests run the turn checks of FR-REQPREP-014 against the conforming transcript.
3. The checks pass.
4. The tests run the checks against each broken transcript.
5. Each broken transcript fails with its own reason.
6. The maintainer reads the result without any model call.

## Alternative and error flows

- **3a. The conforming transcript fails:** the test fails and the maintainer sees the turn and reason reported by the checks.
- **5a. A broken transcript passes, or fails with another reason:** the test fails.
- The broken transcripts are: two questions in one message; two questions in two messages of one turn; a question without a recommendation; no priority question; fewer than three question turns.

## Postconditions

- A defect in the turn checks shows in the offline tests, before the evaluation runs a model.
