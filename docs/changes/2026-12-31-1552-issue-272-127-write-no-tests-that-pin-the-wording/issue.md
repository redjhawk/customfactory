# Issue #272 [#127] Write no tests that pin the wording of documentation

Part of #127

**Outcome**
The owner's documentation changes merge without tests that pin their wording, so that a later change to the same document does not break them or conflict with them.

**Situation**
#235 only rewords two specifications. Its pull request #259 changed about 300 lines of `tests/changelog-checks.test.sh`, mostly searches for literal phrases in those documents. The test file is locked after the TDD red commit, so when #216, #255 and #256 changed the same file, the run stopped with `merge-conflict` and needed the owner. The tests stage already allows `no-tests.md` for a documentation-only change, but the author wrote tests anyway, and no reviewer rule rejects them.

**Visible behavior**
- A change that only edits prose for people (specifications, use cases, guides) → the run writes no test for it, records the reason in `no-tests.md`, and goes on to implementation and review.
- A change with behaviour and documentation → its tests cover the behaviour only; the reviewers check the documentation.
- A test that asserts the wording of prose → the standards reviewer reports it as a test finding that asks to remove it.

**Decision rules**
1. No new test asserts the wording of a document written for people, nor that a phrase is absent from it.
2. Text that a program reads is behaviour and may be tested: markers, headings or fields a script parses, a command's output, a changelog fragment's format, links that must resolve.
3. The test cases of a documentation-only change say that review checks them; they ask for no automated test, and no gate demands one.
4. The rule holds for every project, not only the factory. Existing tests stay as they are.

**Acceptance examples**
- An issue that asks to say "release v1.5.0 consumed the fragment" in a specification → no test file changes, `no-tests.md` gives the reason, and the run reaches review.
- A change to a command's error message and to its guide → a test checks the message the command prints; none searches the guide.
- A diff with a test that searches `functional.md` for a sentence → the standards review has a finding on that test.
- A diff with a test that a script parses a fragment's `Step:` line → no such finding.

**Feature path**
1. Run the evaluations of the test author and of the standards reviewer → the new scenarios for the examples above pass at their bar.

**Out of scope**
- Removing the wording tests that already exist: a later change.
- Merging changed lines of locked test files automatically.
- Identifiers that two changes choose at the same time: the sibling use case.

**Documentation**
- The `factory-testing-rules` skill and its installed copies: the rule, with a good and a bad example.
- `core/docs/WORKFLOW.md`: what the tests stage does with a documentation-only change.
- The changelog fragment of the change in `changelog.d/`.

**Depends on**
- nothing.


## Comments by trusted authors

