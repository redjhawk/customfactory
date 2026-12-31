# UC-PROSETEST-005: Learn the rule from the testing skill in any project

**Covers:** FR-PROSETEST-001, FR-PROSETEST-002, FR-PROSETEST-003, FR-PROSETEST-004

## Actor

Test author, or a person following the skill; in any project that installs or updates the factory.

## Preconditions

- The project has the `factory-testing-rules` skill installed or updated.

## Main flow

1. The actor reads the skill.
2. They find the rule: no test asserts the wording of a document written for people, nor that a phrase is absent from it; the reviewers check prose.
3. They find that text a program reads or prints (markers, headings or fields a script parses, a command's output, a file format, links that must resolve) is behaviour and may be tested.
4. They read a bad example (a test that searches a specification or guide for a sentence) and a good example (a test that checks a parsed field or a command's printed message).
5. They write tests for behaviour and leave prose to the reviewers.

## Alternative and error flows

- **2a. Reading the rule in another project or language:** it names no file, stage, command or tool of the factory, so it applies unchanged.

## Postconditions

- The actor knows which text may be tested and which is left to review.
