# What a run costs, and how to spend less

This guide is for the owner of a project that uses the factory. It covers three things: where the tokens of a run go, what the factory does about it without any setting, and what to turn on in a new project. Every number below was measured on the evaluation fixture (`evals/`: a small Node shop, a change through every stage). On a real project, a run costs more, and the proportions stay roughly the same.

## Where the tokens go

A change runs about a dozen agent sessions: spec, use cases, test cases, technical specification, tests, implementation, verify, two reviewers and a triage per review round, and a merge agent when the base branch moved. Each session makes 5 to 20 requests (turns). **Every turn resends the session's whole context.** Claude Code caches that context, so most of it is billed as a cheap cache read, but it is written to the cache once per session.

Measured before 0.7, on one run of the whole pipeline:

- about 60 % of the cost was **writing the context to the cache**. Claude Code's default 1-hour cache is billed at twice the input price.
- most of that context was **the definitions of tools the agent may not use**, plus the MCP servers and skills of the machine. That was 22,000 to 35,000 tokens per turn, before the agent read a single file.
- the agent's own reading and writing was the smaller part.

## What the factory does by default (0.7)

Nothing to configure. A project that updates to 0.7 gets all of these:

| What | Effect measured |
|---|---|
| **Only the profile's tools** (`claude --tools`), **no MCP server** (`--strict-mcp-config`), a **5-minute prompt cache** (`FACTORY_PROMPT_CACHE_TTL`) | −52 % on every evaluation scenario on a machine with MCP servers configured; −25 to −40 % on a bare GitHub runner |
| **A model per agent**: Sonnet for `usecases`, `testcases`, `techspec`, `review-standards`, `merge` and `tickets`, whose work a gate or a later agent checks; Opus for the others | −46 to −71 % on those agents' scenarios, all still 3/3; a whole run −19 % |
| **Delta reviews**: from the second review round, the reviewers review the changes since the previous round | −11 % per round-2 review, and the findings of round 1 are not raised again (each repeated finding costs a triage and can cost a round) |
| **The allowed commands in each prompt**: every agent is told which commands its Bash runs, one per call, or that it has no Bash | refused tool calls 24 → 0 and −15 % on verify, repair, merge and review scenarios |
| **A stop at the agent's limit**: an agent that reaches `FACTORY_MAX_TURNS` (or `FACTORY_MAX_BUDGET_USD`) stops the run for the owner | before, such a run failed as an error, and the supervisor reran the same session up to five times (three relaunches, two repairs) |

Together they took the whole pipeline on the evaluation fixture from $2.84 to about $0.95 per run, with the same results.

## What to turn on in a new project

After `install.sh --with-github` and the steps of [GITHUB.md](GITHUB.md):

1. **Create the optional labels** once. `factory doctor` warns about any that are missing.
   ```sh
   gh label create factory:small   --color C2E0C6 --description "Agent factory: no use cases or technical specification"
   gh label create factory:tickets --color 5319E7 --description "Agent factory: split this request into use cases"
   ```
2. **Label small changes `factory:small`**: a wording fix, one rule, a change to one function. The run skips the use cases and the technical specification: −16 % on the fixture, more on a real project, where the technical specification reads more code. The specification, test cases, tests, review and verify still run. With components, the technical specification still runs, because it binds the change to its components.
3. **Set a budget per agent session** if you want a hard cap: `FACTORY_MAX_BUDGET_USD=5` in `.factory/config.sh` or as a repository variable. A session that reaches it stops the run for you (`agent-limit`) instead of running on. Choose a value well above a normal session. On the fixture a session costs $0.03 to $0.30; on a real project, look at the logs (below) before choosing.
4. **On a private repository**, set the repository variable `FACTORY_SUPERVISOR_LOOP=off`. This one saves Actions minutes (about 37,000 a month), not tokens.
5. **Keep the defaults for model and effort** unless a stage keeps costing you review rounds. To spend more on one agent, raise only that one: `FACTORY_EFFORT_IMPLEMENT=high`, or `FACTORY_MODEL_TECHSPEC=claude-opus-5-5`. `FACTORY_MODEL=claude-opus-5-5` puts every agent back on Opus, as before 0.7.
6. **Run `.factory/core/bin/factory doctor`**: it prints the model and effort of every agent and the labels it found.

Settings that rarely need changing:

- `FACTORY_PROMPT_CACHE_TTL=1h`: only if your test suite runs longer than 5 minutes inside one agent turn. The cache would expire while it runs.
- `FACTORY_MAX_TURNS` (150): raise it if a large change stops as `agent-limit` while the agent was making progress (read its log first).
- `FACTORY_SKIP_STAGES="usecases techspec"`: `factory:small` for every change. Only for a project whose changes are all small.

## Splitting work so that it costs less

- **One use case per issue.** A large issue makes every agent read more and makes review rounds more likely. `/factory-request` and the `factory:tickets` label split a request into use cases (see [OPERATING.md](OPERATING.md)).
- **A complete issue.** Questions stop the run at the specification, and every answer reruns that stage. An issue with its rules, acceptance criteria and feature path avoids them.
- **A monorepo declares its components** (`FACTORY_COMPONENTS`, [CONFIGURATION.md](CONFIGURATION.md#monorepos-components-factory_components)). A change then runs only the suite, tools and live system of the component it touches.

## Measuring what a run costs

Every agent session leaves its JSON result in the run's logs: on GitHub, the run's artifact `factory-logs-<issue>-<attempt>`; locally, `FACTORY_LOG_DIR`. Each file holds the cost and the tokens. `total_cost_usd` is the list price; on a subscription it is what the session counts against your limits.

```sh
for f in factory-logs/*.json; do
  jq -r --arg a "$(basename "$f" .json)" '"\($a)\t\(.num_turns) turns\t$\(.total_cost_usd)\t\(.modelUsage | keys | join(","))"' "$f"
done
```

An agent with many more turns than the others, or refused tool calls (the `## Permission denials` section of its `.log`), is the first place to look. A command it keeps trying belongs in `FACTORY_CODE_COMMANDS` or `FACTORY_VERIFY_COMMANDS` if it should be allowed. If it should not, it belongs in `.factory/local/prompts/<stage>.md` as a rule ([CUSTOMIZING.md](CUSTOMIZING.md)).
