# UC-ISSUEID-298-01: A digit-first subject is read like any other

**Covers:** FR-ISSUEID-298-01

## Actor

Factory, running the gates of a change.

## Preconditions

- A subject `2FA` holds `FR-2FA-001`, and the change adds `FR-2FA-273-01`.

## Main flow

1. The spec gate reads the changed functional specification and counts `FR-2FA-001` and `FR-2FA-273-01` as requirements; it passes.
2. The use case gate reads a use case that cites `FR-2FA-273-01` only; it passes.
3. The test case gate reads test cases that cite both requirements; it passes.
4. The developer finishes the change with both requirement lines in place; the implement gate passes.

## Alternative and error flows

- **1a. The changed specification defines no requirement but these two:** the spec gate still passes, because it reads both.
- **2a. The use case cites only `FR-2FA-001`:** the use case gate passes.
- **3a. No test case cites `FR-2FA-273-01`:** the test case gate fails with `requirement FR-2FA-273-01 has no test case`. A test case citing `FR-2FA-001` does not count for it.
- **4a. The line of `FR-2FA-001` or `FR-2FA-273-01` is deleted or emptied:** the implement gate fails with `requirement FR-2FA-001 was deleted from <file>` (or `was emptied in <file>`, or the same for `FR-2FA-273-01`).

## Postconditions

- A subject that starts with a digit changes no gate outcome compared with a subject that starts with a capital.
- The technical specification of the subject documents the same subject grammar the gates use.
