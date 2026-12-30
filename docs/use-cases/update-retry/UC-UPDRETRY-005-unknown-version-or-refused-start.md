# UC-UPDRETRY-005: Unknown version or refused start

**Covers:** FR-UPDRETRY-014, FR-UPDRETRY-015, FR-UPDRETRY-016

## Actor

Supervisor (Owner reads the summary).

## Preconditions

- An open issue the factory gave up on; a newer version may be installed.

## Main flow

1. The factory version at the time of the stop cannot be known.
2. The supervisor does not resume the issue.
3. Its summary line says that the factory version at its stop is unknown and that it waits for the owner.

## Alternative and error flows

- **1a. The installed version cannot be read:** no issue is tried in this pass, and the summary says the installed version is unreadable. A later pass that reads it works as usual.
- **2a. The start of an update retry is refused** (the dispatch fails): the summary reports the failure and the issue stays eligible for the next pass.

## Postconditions

- No issue is resumed on a guess about versions.
- A refused start loses no eligibility.
