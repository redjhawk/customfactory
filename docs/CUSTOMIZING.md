# Customizing the factory without forking it

Everything project-specific lives in files that updates never touch: `.factory/config.sh` ([CONFIGURATION.md](CONFIGURATION.md)) and `.factory/local/`. Local extensions **add** to the core; they never replace it, so the project keeps receiving the core's fixes ([ADR 0002](adr/0002-local-extensions-add-never-replace.md)).

## Rules for agents: `.factory/local/prompts/`

| File | Appended to |
|---|---|
| `common.md` | every stage's prompt, under "Project rules for every stage" |
| `<stage>.md` | that stage's prompt: `spec`, `usecases`, `testcases`, `techspec`, `tests`, `implement`, `verify`, `review-spec`, `review-standards`, `triage`, `merge`, `repair` |

Write a rule only when you can name the concrete mistake it prevents: use the decision-record design-consequence test for rules too. State the target behaviour positively and once ("put every test in `server/tests/`", not "don't put tests in src"); the skill `factory-writing-for-agents` is the guide, and the repair agent follows it when it adds a rule. `factory doctor` warns about a file that extends no stage.

Examples from atalaya: the project boundary (`SCOPE.md`) and its language rules in `common.md`; where tests go and which identity cases every test of the device API covers in `tests.md`; the listeners and the fingerprint header in `verify.md`.

**Prefer a skill** for knowledge that also helps people and interactive sessions (how the project writes errors, its architecture): put it in a skill folder of `FACTORY_SKILL_DIRS`, and every agent gets it listed with its description. Use a local prompt for rules that only make sense inside the factory's stages.

## Stricter gates: `.factory/local/gates.sh`

A function `local_<gate>` runs after the core gate passes, and its failure fails the gate (with its last line as the reason). Gates: `gate_spec`, `gate_usecases`, `gate_testcases`, `gate_techspec`, `gate_red`, `gate_green`, `gate_verify`. They run in the factory's shell, with its helpers (`changed_files`, `test_files`, `requirement_ids`…).

```bash
# Every new migration comes with a down migration.
local_gate_green() {
  local f
  for f in $(changed_files 'server/migrations/*.up.sql'); do
    [ -f "${f%.up.sql}.down.sql" ] || { echo "$f has no down migration"; return 1; }
  done
}
```

A local gate can only make a gate stricter. To relax one, change the configuration (paths, patterns) or propose the change to the factory itself.

## Around stages: `.factory/local/hooks.sh`

`hook_before_<stage>` and `hook_after_<stage>` run around each stage, in the factory's shell, for things like warming a cache or exporting metrics. A failing hook fails the run. Keep them small: the stages, not the hooks, are what the gates judge.

## Findings the project does not want: `.factory/local/out-of-scope.md`

The triage agent reads it: kinds of review finding the project rejects (a style the linter already enforces, a refactoring the team decided against). Such findings get `followup: none` instead of a note or an issue. Write one kind per line, with the reason.

## Account limits of other providers

`FACTORY_LIMIT_PATTERN` (in `config.sh`, and as a repository variable for the supervisor) adds an extended regex to the table of account-limit messages, for a provider or a gateway the factory does not know. A matching failure pauses the run until the account answers again.

## What not to customize

- **`.factory/core/`**: edits are kept on update and merged three-way, but each one is a merge you will carry. Put the change in `.factory/local/`, or propose it to the factory, where every project gets it.
- **The workflows**: same. Repository variables cover the runner, the branch, the label, the supervisor and the updates.
