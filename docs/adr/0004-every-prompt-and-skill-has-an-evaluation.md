# Every prompt and every skill has an evaluation, and a change to one runs it

A stage prompt or skill edited only because it reads better could quietly make agents worse at their job while offline tests remain green: no offline test reads a prompt the way a model does. Each prompt and skill is covered by at least one scenario in `evals/scenarios/` that runs a real agent through the factory's own `run_agent` and checks the outcome by script (`tests/static.test.sh` fails when one is missing); a pull request that touches `core/` or `skills/` runs the real evaluations.
