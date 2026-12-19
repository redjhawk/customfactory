# AI requests: technical specification

Functional specification: [functional.md](functional.md). Issue #91 (part of #89). Builds on `supervisor-queue-priority` (#90, on the base branch).

## Tiers

- **Bash scripts (`core/bin/lib.sh`, `core/bin/factory.sh`, `core/bin/gates.sh`)**: affected, the factory opens the issues. See Design, shell side.
- **Supervisor (`core/bin/supervisor.mjs`)**: affected, the queue order and the summary. See Design, supervisor side.
- **Prompts (`core/prompts/triage.md`)**: affected, the triage judges the kind of a follow-up.
- **`core/bin/tickets.sh` (split sub-issues)**: not affected. It already opens sub-issues of the split issue, with `type:use-case` and no priority label (FR-AIREQ-004); a test proves it.
- **Workflow templates, skills, installer**: not affected.
- **Persistence, migrations, API contract, components**: not affected. The only state is labels and issue bodies on GitHub, read at every pass; `followups.md` gains one line per record. One component, no contract file. Nothing is hard to undo: an AI request is an issue the owner can close or relabel.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GLOSSARY.md`, `CHANGELOG.md`, `core/VERSION` (release `0.16.0`, minor: new behaviour, no action needed).

## Design

### The factory priority is written in the AI request body

The supervisor must tell `set by the factory` from `set by the owner` without state. The factory writes `<!-- factory-priority: must|should|could -->` in the AI request's body at creation. The supervisor reports `set by the factory` when the request has exactly one `priority:*` label and it equals that marker, `set by the owner` otherwise (changed, removed, doubled, or no marker). The body is never edited by the factory afterwards, except once, right after opening, to add the work issue (below).

### Shell side (`core/bin/lib.sh`)

- Constants `TYPE_AI_REQUEST="type:ai-request"`; `ensure_type_label` gets a case for it (colour `FBCA04`, description "Work the factory opened for itself; the owner may change its priority"). No `--force`: existing labels stay (FR-AIREQ-008).
- `ensure_priority_label <must|should|could>`: `gh label create priority:<x>` without `--force`, failure ignored (label exists or cannot be created: the AI request is then opened with the labels that exist).
- `in_open_request <issue>`: walks `parent_issue` upward (at most 10 levels). Returns 0 when an ancestor's labels (`gh issue view <n> --json labels,state`) contain `type:request` or `type:ai-request` and its state is `OPEN`. A failed read of an ancestor stops the walk and returns 1 (no open request, FR-AIREQ-002). The issue itself is not tested.
- `open_ai_request <priority> <rule> <why> <work title>`: prints the new AI request's URL, returns 1 on failure. Ensures `type:ai-request` and the priority label, then `gh issue create --title "<work title>" --label type:ai-request --label priority:<priority> --body <body>`. The body says that the factory opened it, `<why>`, the priority and `<rule>`, that the owner may change the priority label (the factory never does), and carries the marker. Opened before its work, so the work's body can say `Part of #<AI request>`.
- `finish_ai_request <ai request> <work>`: `gh issue comment` is not used; the body is edited once (`gh issue edit --body`) to add the line `Work: #<work>`, and `link_sub_issue <ai request> <work>` makes the work a sub-issue. Both failures are logged only, as for every sub-issue link (the work's body says `Part of #<AI request>`). The edit rewrites the body the factory wrote itself, never an owner's text.
- `priority_for_kind <kind>`: `bug` → `should`; anything else (`improvement`, `documentation`, empty, unknown) → `could`. Base bugs pass `must` directly.

### Follow-ups (`create_followups` in `core/bin/factory.sh`)

For a `followup: issue` finding:

1. `in_open_request "$ISSUE"` true: unchanged, a `type:technical` sub-issue of `$ISSUE`, no priority label (FR-AIREQ-001).
2. Otherwise: `open_ai_request "$(priority_for_kind "$kind")" … "$title"` where `kind` is the triage's `kind`, then the work is created as today with `Part of #<AI request>` in its body, then `finish_ai_request`. One AI request per follow-up (FR-AIREQ-002, 006, 007).

The work's title keeps its `origin_prefix`; the AI request's title equals it.

Records and resuming (FR-AIREQ-005): the section `## <id> <title>` of `followups.md` is the record. For case 2 the section is written right after the AI request is created, with the line `AI request: <url>`; the line `Issue: <url>` is added once the work exists. On a rerun, a section that holds `Issue:` or `Issue creation failed:` is done (as today); a section with `AI request:` and neither is resumed: the work is created under that AI request, no second one. A failure to open the AI request writes `Issue creation failed: …` as today and goes on; a failure to open the work does the same and leaves the AI request open with no work.

`core/bin/gates.sh` `validate_triage`: accepts an optional `kind` string on a finding (no new constraint: a missing or unknown kind means `could`). `core/prompts/triage.md`: for `followup: "issue"`, the triage writes `"kind": "bug|improvement|documentation"` (bug: behaviour that will go wrong; improvement; documentation), and the JSON line of the prompt lists it.

### Base bug (`wait_for_base_fix` in `core/bin/factory.sh`)

The existing check stays first: an open `base-bug` issue is reused (a legacy one, or the work of an earlier AI request), and nothing is created (FR-AIREQ-005). When none is open: `open_ai_request must "a base bug blocks #$ISSUE in the factory" …` (failure: `die "could not open the AI request for the base bug: …"`), then the base bug is created as today with `Part of #<AI request>` added to its body and the labels `base-bug`, `type:technical`, then the factory label, then `finish_ai_request`. The AI request carries neither `base-bug` nor the factory label (FR-AIREQ-003). If the base bug cannot be opened, the run dies and the empty AI request stays open, never in focus.

### Reuse of an empty base-bug AI request (#143, FR-AIREQ-018, 019)

Reason: a base bug whose creation failed after its AI request was opened left that AI request empty, and every rerun opened another. Scope: `wait_for_base_fix` and one helper in `core/bin/lib.sh`; the follow-up path and the supervisor are unchanged. Risk: low (a read-only search, then the same writes as today).

- `find_empty_base_ai_request`, in `core/bin/lib.sh`: prints the number of the lowest-numbered eligible AI request, or nothing. It lists `gh issue list --state open --label type:ai-request --json number,body --limit 200`, sorts by number in `jq` (never relying on the listing order), and keeps those whose body has the line `<!-- factory-priority: must -->` and no line starting with `Work: #`. For each remaining candidate in ascending order it reads the sub-issues (`gh api repos/{owner}/{repo}/issues/<n>/sub_issues -q length`); the first one with 0 is printed. A failed list prints nothing (a new AI request is opened, as before); a failed sub-issue read skips that candidate (never reuse what cannot be proved empty). Only the marker is read, never the labels, so an owner's relabelling keeps the reuse (FR-AIREQ-018); the closed ones are not listed (`--state open`).
- `wait_for_base_fix`: the open `base-bug` check stays first and wins (UC-AIREQ-008 2c). When none is open: `ai=$(find_empty_base_ai_request)`. When `ai` is empty, the path is unchanged (`open_ai_request must …`, `die` on failure). Otherwise no AI request is opened and no label is touched. The base bug is created as today, with `Part of #<ai>.`. Then `finish_ai_request "$ai" "$bug" "$title"`.
- `finish_ai_request <ai> <work> [<title>]`: an optional third argument; when given, the same `gh issue edit` call also sets `--title "<title>"`. For a reused AI request the title is the base bug's literal `$title`, the body gets `Work: #<work>`; labels are never passed to `gh issue edit`. The new-AI-request path passes no title (its title is already right). Failures are logged only, as today; if the edit fails, the base bug stays under the AI request by its sub-issue link and its `Part of #<ai>` line.
- Resuming: the AI request number needs no record in the change folder; the marker, the missing `Work:` line and the missing sub-issue are the record, so another change finding the base branch failing reuses it too. When the sub-issue link failed but the `Work:` line was written, the AI request is no longer eligible (it names work), and the base bug is open, so the open `base-bug` check handles the next run.
- Concurrency: runs are serialized as today (one base bug at a time).

### Link before anything that can stop the run (#144, FR-AIREQ-020)

Reason: the base bug must be a sub-issue of its AI request, and named in its body, whatever happens afterwards; otherwise a run that stops after creating the bug leaves it loose (not ordered first, FR-AIREQ-011) and its `must` AI request with no work. Scope: the order of the steps in `wait_for_base_fix`, tests, docs. Risk: low, no new write. No migration, nothing hard to undo.

Order of the writes in `wait_for_base_fix` when no `base-bug` issue is open (the order of the Base bug section above is amended to this one):

1. Open or reuse the AI request (`open_ai_request` or `find_empty_base_ai_request`).
2. `gh issue create` of the base bug (labels `base-bug`, `type:technical`, body with `Part of #<AI request>.`). The labels are set by this same call: no `gh issue edit` of the base bug follows.
3. `finish_ai_request "$ai" "$bug" "$reused"`: the AI request body edit (`Work: #<bug>`, plus the title when reused) and `link_sub_issue`.
4. Only then `stop_for_user waiting base-bug`, which marks the change `factory:waiting` (`set_stage_label`, failures ignored) and posts the stop comment.

Nothing that can fail or die sits between steps 2 and 3, and no write on the base bug precedes step 3. The factory label is never added to the base bug by `wait_for_base_fix` (the supervisor and `factory run` add it when the bug is launched), so the failing write that tests inject is the first write after the link (the stop comment or the stage label of the change). A future edit of the base bug (a label, a comment) goes after step 3. `finish_ai_request` failures stay logged only (UC-AIREQ-009 1b). On a rerun the open `base-bug` check wins and opens nothing; the link already exists.

### Supervisor side (`core/bin/supervisor.mjs`)

All rules stay pure exported functions.

- `AI_REQUEST_LABEL = 'type:ai-request'`, added to `EXCLUDED_LABELS` (never launched itself, FR-AIREQ-010); `BASE_BUG_LABEL = 'base-bug'` (not excluded).
- `requestLookup`: `isRequest` is true for `type:request` or `type:ai-request`; `requestOf` is otherwise unchanged (parent or grandparent), so every rule of #90 applies to an AI request. Open or closed state of the request is not read by the supervisor, as in #90: a closed AI request is not a candidate source, since its work is closed with it or is handled by the owner; the shell side (`in_open_request`) is the only place that tests the state.
- `isAiRequest(labels)`: `labels.includes(AI_REQUEST_LABEL)`.
- `gateByPriority` is unchanged. `planQueue` adds `kinds: Map<number, 'base-bug' | 'ai-request' | 'owner'>` to its result for the surviving candidates: `'base-bug'` when the candidate has the `base-bug` label and its request is an AI request, else `'ai-request'` when its request is an AI request, else `'owner'` (loose issues are `'owner'`; they have no rank and come last anyway).
- `requestFocus(candidates, inFactory, requestOf, rankOfRequest, isAi, isBaseBug)`: issues that are base bugs under an AI request are ignored when computing `started` and `waiting` and are always ready (FR-AIREQ-011). `first` orders by `(rank, isAi(r) ? 1 : 0, number)` (FR-AIREQ-012).
- `launchQueue(candidates, ranking, order, ranks, kinds)`: sort key becomes `kinds.get(n) === 'base-bug' ? 0 : 1`, then `ranks.get(n) ?? 3`, then `kinds.get(n) === 'ai-request' ? 1 : 0`, then place, agent order, age, number (FR-AIREQ-011, 013). A base bug's own rank (its AI request's priority) only gates it; it does not order it.
- `formatQueue(queue, ranks, kinds)`: `#N (base bug)`, `#N (<priority>, ai-request)`, otherwise as today (FR-AIREQ-015).
- `aiRequestLines(open)`: for each open issue with `type:ai-request`, sorted by number: `ai-request #N: <state>, set by the factory|the owner`, where state is `must|should|could|wont`, `no priority` or `conflicting priority labels` from `priorityOf`, and the setter follows the marker rule above (FR-AIREQ-014). `main()` prints these lines after the queue line, in the same block as the queue (printed when a place is free, in `--dry-run` too, FR-AIREQ-016). `--dry-run` already performs no write.
- `launchQueue` ordering is applied before the ranking agent's output, so the agent never moves a candidate ahead of one that comes before by these rules.
- No supervisor code adds, removes or edits a priority label (FR-AIREQ-009); a test records the `gh` calls of a pass.

### Errors, concurrency, compatibility

- GitHub failures while reading a request: the issue is loose (as #90). Failures while opening: see Design, shell side.
- A base bug is a single issue at a time (existing check); passes and runs are serialized as today.
- Compatibility: owner requests and loose issues behave as in #90. Open `base-bug` issues that predate this change have no AI request: they are reused as today and ordered as loose issues (#94 converts them).

## Refactoring

Not needed beyond the new parameters of `requestFocus`, `launchQueue` and `formatQueue`, which gain optional trailing arguments with defaults, so the #90 callers and tests keep working. Risk: low.

## Files to change

- `core/bin/lib.sh`: `TYPE_AI_REQUEST`, `ensure_type_label`, `ensure_priority_label`, `in_open_request`, `open_ai_request`, `finish_ai_request` (optional title), `find_empty_base_ai_request` (#143), `priority_for_kind`.
- `core/bin/factory.sh`: `create_followups`, `wait_for_base_fix` (reuse, #143), `base_bug_body` (`Part of #<AI request>`).
- `CHANGELOG.md` and `core/VERSION`: the 1.2.1 entry for #143 (FR-AIREQ-019), a patch release.
- `core/bin/gates.sh`: `validate_triage` (optional `kind`).
- `core/prompts/triage.md`: the `kind` field.
- `core/bin/supervisor.mjs`: as above; the header comment.
- `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GLOSSARY.md` (`AI request`, `base bug`), `CHANGELOG.md`, `core/VERSION`.
- Tests: `tests/supervisor.test.mjs` (unit), `tests/ai-requests.test.sh` (new, integration and docs).

## Test files per test case

Bash integration tests source `core/bin/lib.sh` with a fake `gh` that scripts issues, labels, parents and states, and logs every call; `factory supervise --dry-run` and the supervisor passes use a fake `gh` and `claude` on `PATH` as in `tests/supervisor-priority.test.sh`.

| TC | File |
|---|---|
| TC-001 to TC-010 | `tests/ai-requests.test.sh` (follow-up and base bug code of `factory.sh`/`lib.sh`, fake `gh`) |
| TC-011 to TC-016 | `tests/supervisor.test.mjs` (unit, node --test) |
| TC-017 to TC-019 | `tests/ai-requests.test.sh` (supervisor passes and a full run with fake agents) |
| TC-020 | `tests/ai-requests.test.sh` (doc checks with `grep`) |

Change #143 (`docs/changes/2026-12-14-1456-issue-143-89-91-reuse-the-ai-request-of-a-base-bu/testcases.md`, its own numbering): TC-001 to TC-009 are in `tests/ai-requests.test.sh` (the fake `gh` gains `sub_issues` listing, `issue edit --title/--body`, and a switch to refuse the first base-bug create); TC-010 (changelog) is in `tests/ai-requests.test.sh` with `grep` too, since no other test file fits.

## Technical IDs

- **TS-AIREQ-001** (`in_open_request`, follow-up placement in `create_followups`): FR-AIREQ-001, 002.
- **TS-AIREQ-002** (base bug under an AI request in `wait_for_base_fix`): FR-AIREQ-003, 005.
- **TS-AIREQ-003** (split sub-issues unchanged, proven by test): FR-AIREQ-004.
- **TS-AIREQ-004** (`followups.md` records, resume without duplicates): FR-AIREQ-005.
- **TS-AIREQ-005** (`open_ai_request`: labels, title, body, marker, `priority_for_kind`, triage `kind`): FR-AIREQ-006, 007.
- **TS-AIREQ-006** (`ensure_type_label`, `ensure_priority_label`: create only, never edit): FR-AIREQ-008.
- **TS-AIREQ-007** (no priority write after creation, supervisor and factory): FR-AIREQ-009.
- **TS-AIREQ-008** (`AI_REQUEST_LABEL` excluded, `requestLookup` accepts it): FR-AIREQ-010.
- **TS-AIREQ-009** (`requestFocus` and `launchQueue` with kinds): FR-AIREQ-011, 012, 013.
- **TS-AIREQ-010** (`aiRequestLines`, `formatQueue`, dry run): FR-AIREQ-014, 015, 016.
- **TS-AIREQ-011** (documentation, changelog, version): FR-AIREQ-017.

- **TS-AIREQ-012** (`find_empty_base_ai_request`, reuse in `wait_for_base_fix`, `finish_ai_request` with a title, changelog): FR-AIREQ-005, 018, 019.

- **TS-AIREQ-013** (link of the base bug right after its creation, before any other write; order documented; `core/bin/factory.sh` `wait_for_base_fix` keeps `finish_ai_request` directly after `gh issue create`, with a comment saying why; changelog 1.2.2 patch entry): FR-AIREQ-003, 005, 011, 020.

Change #144 (`docs/changes/2026-12-14-1919-issue-144-89-91-link-a-base-bug-to-its-ai-request/testcases.md`, its own numbering): TC-001 to TC-005 are in `tests/ai-requests.test.sh`. The fake `gh` gains a switch to fail a named write after the link (the stop comment or the stage-label edit of the change) and one to refuse the sub-issue link, and logs every write in order (TC-003 compares positions). Files to change for #144: `core/bin/factory.sh` (comment and order guard only), `CHANGELOG.md`, `core/VERSION` (1.2.2), this file, `tests/ai-requests.test.sh`.

## Release check that survives later releases (#161, FR-AIREQ-021)

Tier: tests only. Shell, supervisor, prompts and documentation are `not affected`: no product code, no schema, no API change. Refactoring: none (the change replaces two lines of one test). Risk: low.

Design, in `tests/ai-requests.test.sh`, replacing the `core/VERSION` equality check of `#144 TC-003` (the `add is "core/VERSION" ... "1.2.2"` line and its `expect`):

- A function `release_problems <version> <changelog text>` prints one problem per line, nothing when the release is fine. It does not read the repository, so cases feed it literal fixtures.
- Version: trim all whitespace (`tr -d '[:space:]'`). Empty → problem `core/VERSION is empty`. Otherwise compare with the floor `1.2.2` using `sort -V`: when the lowest of the two is not `1.2.2`, report a problem naming `1.2.2` as the minimum. `sort -V` gives the numeric comparison (`1.2.10` > `1.2.2`) and handles versions with fewer parts (`0.15.1`).
- Changelog: the existing awk extraction of the `## 1.2.2` section and its `base bug` + `sub-issue|link` grep move into the function unchanged in behaviour; a missing section or a section without that line gives a problem that the 1.2.2 entry is missing. This keeps the check of lines 1203-1207 (the old CHANGELOG expectation is now produced by the function).
- The test runs the function on the fixtures of TC-001 to TC-008, then once on the real `core/VERSION` and `CHANGELOG.md` (TC-009), each through `expect`.
- No literal equality to `1.2.2` remains in the file; `1.2.2` appears only as the floor and in the fixtures.

Files to change: `tests/ai-requests.test.sh` only. `CHANGELOG.md` and `core/VERSION` stay as they are: the change touches only a test, and releases are cut separately.

Test files per test case (numbering of `docs/changes/2026-12-14-2031-issue-161-91-144-stop-pinning-core-version-to-1-2/testcases.md`): TC-001 to TC-009 are all in `tests/ai-requests.test.sh`. TC-009 runs the file itself and greps it for the old expectation text.

- **TS-AIREQ-014** (`release_problems`: version at or above the 1.2.2 floor by `sort -V`, whitespace trimmed, empty refused; CHANGELOG `## 1.2.2` section kept as a requirement; no equality pin): FR-AIREQ-021.

## One creation per AI request (#145, FR-AIREQ-022, 023)

Tiers: only `core/bin/lib.sh` (shell side) is affected. Supervisor, prompts, `factory.sh` callers, installer: not affected (callers already treat a failed `open_ai_request` as "not opened"). Persistence, migration, API contract, components: not affected; nothing is hard to undo. Refactoring: none. Risk: low (one read added, one write removed).

Reason: `open_ai_request` retried `gh issue create` without the priority label after any failure; a timeout or 5xx after GitHub created the issue produced a second, unprioritised AI request.

Design, in `core/bin/lib.sh`:

- New helper `priority_label_missing <priority>`: returns 0 only when the repository was read and has no `priority:<priority>`. It runs `gh label list --search "priority:<priority>" --limit 100 --json name -q '.[].name'`; a failed call returns 1 (unreadable counts as "exists", so the label is requested); otherwise it returns 0 when no output line equals `priority:<priority>` exactly (`grep -qxF`, since `--search` is a substring match).
- `open_ai_request`: after `ensure_priority_label`, builds `label_args=(--label "$TYPE_AI_REQUEST")` and appends `--label "priority:$priority"` unless `priority_label_missing` returns 0. It then calls `gh issue create` exactly once; on failure it prints the output and returns 1. The second `gh issue create` and its `||` chain are removed. The comment above the function says the label is left out only when the read proves it missing.
- `ensure_priority_label` is unchanged (create only, failure ignored), so the label is created when possible and the read then finds it.
- Concurrency and errors: no state is kept; each call reads and creates once. A creation that fails after GitHub created the issue leaves at most that one issue (reported as not opened; the owner or the empty-AI-request reuse of #143 handles it).
- Compatibility: callers (`create_followups`, `wait_for_base_fix`, `core/bin/priority-migration.sh`) keep the same contract: URL on stdout, return 1 on failure.

Files to change: `core/bin/lib.sh`, `CHANGELOG.md` (new top section `1.2.5`, patch, saying the creation of an AI request is no longer retried without its priority label), `core/VERSION` (`1.2.5`), `tests/ai-requests.test.sh`, this file.

Test files per test case (numbering of `docs/changes/2026-12-14-2340-issue-145-89-91-retry-an-ai-request-without-its-p/testcases.md`): TC-001 to TC-011 are all in `tests/ai-requests.test.sh`. Its fake `gh` gains: a switch to fail `issue create`, one to create the issue and then exit non-zero, one to refuse `label create`, a `label list` answer (readable with a set of names, or failing), and a count of `issue create` calls in its log. TC-011 greps the top section of `CHANGELOG.md` for the literal phrase the test fixes (no retry without the priority label).

- **TS-AIREQ-015** (`open_ai_request` creates once; `priority_label_missing` read, unreadable means exists; no retry; changelog): FR-AIREQ-022, 023.

## Manual follow-ups

None. Existing factory issues are converted by #94; `ai-dev` is removed by #92.
