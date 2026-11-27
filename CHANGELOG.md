# Changelog

## 0.1.0 — 2026-11-27

First version.

- Factory engine generalised from the pricetracker factory: stages, gates, state, supervisor, repair, workflows; every project-specific command and path in `.factory/config.sh`.
- New stages and gates: `verify` (feature path on the running system), two-axis review in parallel, one-way doors, single writer of the glossary and decision records, follow-up threshold in triage.
- Extension points: `.factory/local/` prompts, gates, hooks, out-of-scope list.
- Non-destructive installer with manifest, `*.factory-new` for edited files, marked blocks, dry run, uninstall.
- Skills: `factory-request`, `factory-decision`, `factory-testing-rules` and `factory-writing-for-agents` (from mattpocock/skills, MIT).
- `factory doctor` health check.
- Offline tests: installer, gates, end-to-end run with stub agents, supervisor.
