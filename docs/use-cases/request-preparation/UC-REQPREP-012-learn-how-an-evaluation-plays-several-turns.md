# UC-REQPREP-012: Learn from the evaluation guide how a scenario plays several turns

**Covers:** FR-REQPREP-017

## Actor

Maintainer of the factory who writes or changes an evaluation scenario.

## Preconditions

- `evals/README.md` exists.

## Main flow

1. The maintainer opens `evals/README.md` to write a scenario that needs an interview.
2. The maintainer finds the description of a session of several turns: the owner's first message, the scripted owner answers in the same session, and the end of the session.
3. The maintainer finds where the scenario keeps the assistant messages and the transcript, and how an infrastructure error differs from a failure.
4. The maintainer writes the scenario following the description.

## Alternative and error flows

- **2a. The maintainer needs a single-message scenario:** the guide still describes it as before.

## Postconditions

- The maintainer wrote a multi-turn scenario without reading the evaluation library's code.
