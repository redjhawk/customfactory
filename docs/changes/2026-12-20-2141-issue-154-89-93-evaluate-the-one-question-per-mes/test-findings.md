# Blocking review findings about the tests (round 2)

## R2-01 [standards] `evals/interview.sh:92`

The R1-02 fix (`interview_log_cost` writing `$LOG_DIR/session-<turn>.json`) has no offline test: tests/interview.test.sh never sets LOG_DIR, so removing the function or its call would leave every test green and the cost back at 0. factory-testing-rules: each behaviour needs a test that fails without it. Suggested fix: add a case in tests/interview.test.sh that runs `interview_play` with the stub and `LOG_DIR` set, and asserts one `session-<turn>.json` per turn holds the stub's result line (and that nothing is written when LOG_DIR is unset).

Triage: Confirmed: `interview_log_cost` (evals/interview.sh:92-98, called at :75) is the fix for the blocking R1-02, but tests/interview.test.sh never sets or mentions LOG_DIR. Removing the call would leave every offline test green and bring back `cost_usd: 0` for the scenario. The stub session command already exists, so a test that runs `interview_play` with LOG_DIR set and checks for one `session-<turn>.json` per turn holding the stub's result line is cheap. Only the test author can add it.

