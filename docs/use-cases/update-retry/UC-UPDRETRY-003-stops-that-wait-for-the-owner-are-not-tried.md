# UC-UPDRETRY-003: Stops that wait for the owner are not tried again

**Covers:** FR-UPDRETRY-006, FR-UPDRETRY-007

## Actor

Supervisor.

## Preconditions

- 1.6.0 is installed and a place is free.
- Issues stopped while 1.4.0 was installed.

## Main flow

1. An issue stopped with questions for the owner. The supervisor's pass leaves it as today; it is not resumed.
2. The same holds for an issue stopped on a one-way door, on sensitive files, by a run cancelled by hand, or waiting for a one-way repair to be merged, and for any stop other than a give-up or `merge-conflict`.
3. An issue given up on with 1.4.0 but labelled `factory-hold` is not resumed.
4. An issue given up on with 1.4.0 that is closed is not resumed.
5. Their summary lines stay as today.

## Alternative and error flows

- **1a. The owner answers or comments:** the issue resumes through the owner comment, as today.
- **3a. The owner removes `factory-hold`:** the issue is eligible again if the other conditions hold.

## Postconditions

- An update only resumes issues stopped by a give-up or a `merge-conflict`, never an issue waiting for a decision of the owner.
