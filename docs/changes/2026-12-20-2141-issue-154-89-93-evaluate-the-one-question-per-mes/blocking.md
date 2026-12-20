# Blocking review findings (round 1)

## R1-02 [spec] `evals/interview.sh:63`

Technical spec, Risks (#154): "Cost: one session of up to 13 calls per run". The evaluation's results are meant to report what a run costs. The player writes each call's output to `$EVAL_RUN_DIR/session-<turn>.jsonl`. `evals/run.sh` run_cost (line 90-94) adds up `total_cost_usd` only from `$dir/logs/*.json`. As a result, every run of `skill-request-interview` reports `cost_usd: 0` in result.json and in the summary, though it is one of the most expensive scenarios (up to 13 model calls). Fix: count the cost of the session calls too, for example by also writing each call's final `{"type":"result",...}` line to `$dir/logs/session-<turn>.json`, which run_cost already reads (LOG_DIR from evals/lib.sh). Keep `session-<turn>.jsonl` where the README says it is.

Triage: Confirmed: `interview_play` writes each call only to `$EVAL_RUN_DIR/session-<turn>.jsonl` (evals/interview.sh:64). `run_cost` in evals/run.sh:90-92 adds `total_cost_usd` only from `$dir/logs/*.json`. So every run of `skill-request-interview` reports `cost_usd: 0` in result.json and the summary, even though it is one of the costliest scenarios. That is a wrong result this change introduces, and the spec's Risks section relies on the cost being known.

