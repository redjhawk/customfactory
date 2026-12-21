# Blocking review findings about the tests (round 1)

## R1-01 [spec] `tests/priority-migration.test.sh:1151`

TC-004 / FR-PRIOMIG-024 ('after it, ai-dev, priority:high and priority:low are still defined'). The `definitions_kept` check reads `$GH/labels.json`, but the fake `gh` handles `label edit` and `label delete` only by logging them to `changes` (line 165, `"label edit"|"label delete") changed ;;`). It never removes anything from labels.json, so `definitions_kept` would pass even if the migration deleted all three definitions. The only part of TC-004 that proves anything is `label_calls`, and that greps for `^label (delete|edit)` alone. A deletion made through the REST API (`gh api -X DELETE repos/{owner}/{repo}/labels/ai-dev`, a route the script already uses for sub-issues) would get past both checks. Suggested fix: have the fake `gh` really drop the label from labels.json on `label delete`, and extend `label_calls` to also match `api` calls that target `/labels` with a DELETE or PATCH method.

Triage: Confirmed: the fake gh handles `label edit|label delete` only with `changed` (tests/priority-migration.test.sh:165) and never edits labels.json, and an `api` call with a non-GET method to any other path (e.g. DELETE repos/{owner}/{repo}/labels/ai-dev) also only logs a change (line 112-113). `definitions_kept` (line 1147-1153) therefore cannot fail, and `label_calls` misses the REST route, so TC-004 does not prove FR-PRIOMIG-024's 'still defined'.

