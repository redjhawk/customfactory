# UC-LAUNCH-004: A stopped issue resumes as today

**Covers:** FR-LAUNCH-005, FR-LAUNCH-006, FR-LAUNCH-007

## Actor

Owner (Supervisor acts).

## Preconditions

- #42 is open, stopped at `factory:needs-input`, without `factory-hold`.
- #70 is an open issue with no stage label.

## Main flow

1. The owner answers the question in a comment on #42.
2. #42 is in the factory (it has a stage label), so the comment resumes its run as today.
3. The run continues from the stage it stopped at.

## Alternative and error flows

- **1a. The owner comments on #70:** it is not in the factory; no run starts.
- **2a. The comment did not start a run:** the supervisor's next pass resumes #42 among the issues in the factory.
- **2b. #42 stopped on a usage limit, a retried stop or a repair:** the supervisor resumes it among the issues in the factory, as today.
- **2c. #42 waited for a closed issue (a base bug):** when that issue is closed, the supervisor resumes #42.
- **1b. #42 has `factory-hold`:** it is not in the factory and is not resumed.

## Postconditions

- Resumptions work with no factory label; only the stage label decides which issues are looked at.
