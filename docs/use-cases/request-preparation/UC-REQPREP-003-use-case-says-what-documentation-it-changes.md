# UC-REQPREP-003: Every use case says what documentation it changes

**Covers:** FR-REQPREP-005, FR-REQPREP-006

## Actor

Owner, running `/factory-request`.

## Preconditions

- The session is at the point of writing the use cases of a request.

## Main flow

1. The skill drafts each use case from its template.
2. In each, a **Documentation** section comes after **Out of scope** and right before **Depends on**.
3. The section lists the user documentation the change updates and what each must say, and the changelog entry the change adds.
4. The owner sees the drafts and approves.
5. The skill creates the issues.

## Alternative and error flows

- **3a. The change touches no user documentation:** the section says `none` with the reason, and still names the changelog entry.
- **4a. The owner asks to drop the section:** the skill keeps it; no use case is created without one.

## Postconditions

- Every created use case has a Documentation section right before Depends on.
