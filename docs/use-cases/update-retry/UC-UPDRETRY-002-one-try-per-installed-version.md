# UC-UPDRETRY-002: One try per installed version, and only for a newer one

**Covers:** FR-UPDRETRY-003, FR-UPDRETRY-004, FR-UPDRETRY-005

## Actor

Supervisor.

## Preconditions

- The supervisor resumed #213 after the update from 1.4.0 to 1.6.0 (UC-UPDRETRY-001).

## Main flow

1. The new try stops with `merge-conflict` (or a give-up). The version of this new stop is 1.6.0.
2. #213 waits for the owner, as today.
3. Later supervisor passes with 1.6.0 installed do nothing for #213.
4. The owner installs 1.7.0. The next pass finds 1.7.0 newer than 1.6.0, comments with both versions and resumes #213 once more.

## Alternative and error flows

- **3a. The owner comments:** the owner comment resumes the issue as today; no update retry is involved.
- **1a. The new try is resumed with the same installed version by mistake of timing** (for example a pass runs twice before the stop is seen): the issue is not resumed twice with 1.6.0, whatever the outcome of its new try.
- **4a. The factory goes back to an older version:** 1.6.0 is replaced by 1.5.0 after a give-up with 1.6.0. 1.5.0 is older than the version of the stop, so nothing is resumed. An equal version resumes nothing either.

## Postconditions

- Each issue is tried at most once per installed version.
- Only a version newer than the version of the stop gives a new try.
