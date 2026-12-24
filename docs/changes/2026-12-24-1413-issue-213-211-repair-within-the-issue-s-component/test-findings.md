# Blocking review findings about the tests (round 1)

## R1-01 [spec] `tests/repair-component.test.sh:192`

TC-001 corner case: 'Same with component `agent`: the permissions are `agent/`'s, not `server/`'s', and FR-REPAIRCOMP-001 says the agent 'is told that component's stack and test hint'. For the agent issue, the test only checks that server's stack literal is absent from the prompt. It never checks that agent's stack ('Shell agent (stack literal A1)') or test hint ('bash agent/tests/run.sh (hint literal A2)') is present. A run context that dropped the Stack line for a bound component, or printed the flat defaults, would still pass. Suggested fix: add hasF checks for both agent literals in prompt 1 of the tc001-agent scenario.

Triage: tests/repair-component.test.sh:192 is named 'the prompt gives agent's stack, not server's' but only checks that server's stack literal is absent. FR-REPAIRCOMP-001 says the repair is told the component's stack and test hint, so a run context that prints no Stack line, or the flat defaults, for the agent component still passes. The test does not prove its case.

