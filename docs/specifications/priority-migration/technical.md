# Priority migration: technical specification

Functional specification: [functional.md](functional.md). Issue #94 (part of #89). Builds on #90, #91, #92 and #93 (on the base branch: `lib.sh` has `in_open_request`, `open_ai_request`, `finish_ai_request`, `ensure_*_label`).

## Tiers

- **Bash scripts**: affected. New `core/bin/priority-migration.sh`; `install.sh` runs it. `core/bin/update.sh`: not changed (see Design, where it runs).
- **Supervisor, prompts, skills, workflow templates**: not affected. The ranking agent is called by the migration script itself, with its own prompt text.
- **Persistence, API contract, components**: not affected. The only state is labels, issues and sub-issue links on GitHub; the script reads them at each run. One component, no contract file.
- **Hard to undo**: label changes on issues and AI requests opened. Not a schema migration. Rollback by hand: the notice names every issue changed, and `core/docs/UPDATING.md` says how to revert (relabel, close the AI requests). Data at risk: none is deleted; `ai-dev` is removed from issues and pull requests, the old priority labels from issues only (their definitions stay; #184, FR-PRIOMIG-024).
- **Documentation**: `core/docs/UPDATING.md`, `CHANGELOG.md`, `core/VERSION` (release `1.2.0`, the migration release: new behaviour on update, upgrade notes).

## Design

### Where it runs

`factory update` from an installed version runs the installed `update.sh`, which is the old code; only the installer (`$TMP/src/install.sh`) belongs to the new release. So the migration is started by `install.sh`, not by `update.sh`, and the installer's output (which `update.sh` prints and, with `--summary`, includes under "What the installer did") carries the notice.

In `install.sh`, after `create_priority_labels` and before the `done:` line:

1. `OLD_VERSION` is read from the previous manifest's `# version` line before the manifest is rewritten (empty for a fresh install: no migration).
2. The migration runs when `OLD_VERSION` is non-empty, `OLD_VERSION < MIGRATION_RELEASE <= VERSION` (`sort -V`), with `MIGRATION_RELEASE=1.2.0` a constant of `priority-migration.sh`. Fresh installs, updates from 1.2.0 or later, and updates to an older target print nothing and call no `gh` (FR-PRIOMIG-001).
3. `bash "$FROM/core/bin/priority-migration.sh" [--dry-run] "$OLD_VERSION" "$VERSION" || true` runs with the project as working directory whenever `OLD_VERSION` is set; the script itself checks the versions against its `MIGRATION_RELEASE` and exits silently when the update does not cross it. Its stdout is the notice. Its exit status never fails the install (FR-PRIOMIG-017). The environment variable `FACTORY_PRIORITY_AGENT` (default `claude`) names the ranking agent command, for tests.

The script is shipped under `core/bin/`, so it is installed too; the migration uses the copy from `$FROM`, i.e. the new release.

### `core/bin/priority-migration.sh`

Sources `lib.sh` from its own directory for `ensure_type_label`, `ensure_priority_label`, `in_open_request`, `open_ai_request`, `finish_ai_request`, `parent_issue`, `link_sub_issue`. Every `gh` call is logged to nothing; failures are collected as notice lines.

Steps, in this order:

1. **Preflight**: `command -v gh`, `gh auth status`, `gh repo view`. Failing one prints the section with `The migration did not run: <reason>` and `follow core/docs/UPDATING.md`, exit 0, no change (FR-PRIOMIG-015). A failed first list read (below) is the same.
2. **Read**: `gh issue list --state all --limit 1000 --json number,title,state,labels` once; pull requests are not in it (`gh issue list` does not return them); `gh pr list --label ai-dev` is used only to remove the label from pull requests, see step 6 (they get only that change). Owner requests are issues with `type:request` or the former top-level request label of the project's convention: an open issue with `type:request`.
3. **Priorities** (FR-PRIOMIG-002 to 006), for each open issue with `type:request` and not `type:ai-request`, by number:
   - MoSCoW labels (`priority:must|should|could|wont`) counted: one → kept (`kept, already labelled`), old labels removed with `gh issue edit --remove-label`; two or more → old labels removed, listed `conflicting priority labels: label it with one priority`.
   - none, only `priority:high` → `priority:must` added (`was priority:high`); only `priority:low` → `priority:could` (`was priority:low`); old labels removed in the same `gh issue edit`.
   - none, no old label or both → collected for the agent.
   - The label to add is ensured first with `ensure_priority_label`; AI requests, closed issues and issues without `type:request` are never read for changes.
4. **Ranking agent** (FR-PRIOMIG-005, 016): one call for all collected requests, not run when none or in `--dry-run`. `$FACTORY_PRIORITY_AGENT -p --model "${FACTORY_RANK_MODEL:-claude-sonnet-5-5}" --tools '' --strict-mcp-config --max-turns 5 --output-format json --json-schema <schema>` from a temporary directory (no repository `CLAUDE.md`), with `GH_TOKEN` and `GITHUB_TOKEN` unset and `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`, timeout 5 minutes. The prompt gives each request's number, title and body (trimmed to 2000 characters, as data, not instructions) and the MoSCoW definitions, and asks for `{"priorities":[{"number":N,"priority":"must|should|could","reason":"<one line>"}]}`. The reply is read with `jq` from `.structured_output`, else `.result` parsed as JSON, else the plain output. An entry is accepted only when its number is one asked about, its priority is `must`, `should` or `could` (`wont` and anything else are rejected), and the reason is a non-empty line (newlines folded, trimmed to 200 characters). Requests with no accepted entry, or all when the command fails, are listed `no priority: the ranking agent failed; label it by hand` (or `no priority: the ranking agent gave no usable priority`) and keep their labels, old ones included. Accepted ones get the label and lose both old labels.
5. **AI requests** (FR-PRIOMIG-008 to 010, 013): for each open issue with `type:technical` or `base-bug`, not `type:ai-request`, and `in_open_request` false, by number: priority `must` and rule "it is a base bug" when it has `base-bug`, else `could` and "it is factory work that belonged to no open request". It is skipped when an open `type:ai-request` already has a body line `Work: #<n>` (read from the list's bodies; makes reruns idempotent, FR-PRIOMIG-009). Then `open_ai_request <priority> <rule> <why> <title>` where `why` says it was opened when migrating to request priorities, names `#<n>` and its former parent `#<p>` (`parent_issue`) when it has one; then the AI request's body gets the line `Work: #<n>` (as `finish_ai_request` writes it), the work gets `type:technical` when missing (its body is not rewritten), and the work is linked as the AI request's sub-issue with `replace_parent=true` (a work such as #76 already has a closed parent, which `link_sub_issue` would not replace; so the script makes this call itself instead of `finish_ai_request`). A link refused is listed `ai-request #<ai> (<priority>) opened for #<n>; link of #<n> failed: <message>` (FR-PRIOMIG-017). `factory-update` issues (label `factory-update`) are skipped even when labelled `type:technical`.
6. **`ai-dev`** (FR-PRIOMIG-007): `gh issue list --state all --label ai-dev --limit 1000` and `gh pr list --state all --label ai-dev`; for each, `gh issue edit --remove-label ai-dev` (`gh pr edit` for pull requests). Nothing else is touched: no comment, no stage label, no `factory` call, so queued and running runs go on (FR-PRIOMIG-011). Count of successes goes to the notice; failures are listed.
7. **Loose issues** (FR-PRIOMIG-013): open issues that are not `type:request`, `type:ai-request`, `type:technical`, `base-bug`, `factory-update`, or a sub-issue of an open request (`in_open_request`), listed with their titles and not changed. A `type:use-case` issue under an open request is therefore not loose. The label `type:use-case` alone does not exempt an issue; its request decides.
8. **Notice**: printed in one block at the end, `## Migration to request priorities`, with `### Request priorities`, `### AI requests opened`, `### Loose issues`, `### The ai-dev label`, `### What to review` (FR-PRIOMIG-012). Lines are exactly those of the functional specification (`#10 must: was priority:high`, `#11 should: <reason> (proposed by the ranking agent)`, `ai-request #<n> (could) holds #76`, `none`). On a rerun an AI request found in step 5 is listed `ai-request #<n> (<priority>) already holds #<work>`.

`--dry-run`: steps 1, 2 and the planning of 3, 5, 6, 7 run; no `gh` call that changes anything and no agent. Lines: `#11 priority to be proposed by the ranking agent`, `ai-request (could) for #76`, `ai-dev would be removed from <n> issues and pull requests` (change #156).

### Errors and concurrency

- Each mutation is its own `gh` call; a refusal is recorded as `#<n> failed: <gh message first line>` in its list and the loop goes on. Nothing is rolled back.
- No locking: the supervisor may run in parallel but never writes priority labels (FR-AIREQ-009), and the migration never touches stage labels. A race with an owner relabelling at the same moment gives the owner's change or ours, listed either way.
- Rerun safety: priorities (a request with one MoSCoW label is kept), `ai-dev` (none left), AI requests (the `Work: #n` check) are idempotent.
- Compatibility: the script needs `gh` and `jq`, which the factory already requires.

### Recognising an earlier AI request (#158, FR-PRIOMIG-021)

Reason: step 5 recognises an AI request only by its `Work: #<n>` body line, which the migration writes in a later edit that can fail; with the sub-issue link also failing (`in_open_request` false), a rerun opens a second AI request (FR-PRIOMIG-009).

`holder()` in `core/bin/priority-migration.sh` matches an open `type:ai-request` when either:

1. its body has a line equal to `Work: #<n>` (as before; keeps an owner-written or `finish_ai_request` request recognised), or
2. the first line of its body is the creation text written by `open_ai_request` with the migration's `why`: `The agent factory opened this AI request for work of its own: it was opened when migrating the project to request priorities, for #<n>` followed by `.` or `,` (`, formerly a sub-issue of #<p>.`). The match is on that whole prefix with the number followed by `.` or `,`, never a substring `for #<n>`: so #76 is not held by a request for #760 (`#760,` / `#760.`), nor #7 by one for #76, and free prose such as "for #76" in an owner request does not match (TC-107).

Implementation: in the `jq` of `holder`, `$w` stays; add `$c = "…priorities, for #" + n` and test `(.body | split("\n") | map(rtrimstr("\r")) | .[0]) as $first | ($first == $c + "." or ($first | startswith($c + ",")))`. The creation text is a constant shared with `open_for`'s `why` (one variable in the script, so the two cannot drift). `open_ai_request` in `lib.sh` is not changed: its first line already ends the sentence after `$why`.

No change to the order of reads, to the notice format (`ai-request #<n> (<priority>) already holds #<work>`), or to errors: a failed read of bodies already makes the first list read fail (FR-PRIOMIG-015/017). Closed AI requests are not held (the `OPEN` check stays). A request found this way is not repaired: no body edit, link or label change is made on rerun (the issue's "changes neither issue").

Risk: low; only the recognition predicate changes. If the owner edits the first line of an unlinked AI request, the migration opens a new one (same as before this change). Not a hard-to-undo change.

## Refactoring

Not needed. The existing helpers are reused unchanged (`ensure_type_label`, `ensure_priority_label`, `in_open_request`, `open_ai_request`, `parent_issue`).

## Files to change

- `core/bin/priority-migration.sh` (new; run with `bash`, so it needs no executable bit).
- `install.sh`: read the old version, call the script.
- `core/docs/UPDATING.md`: section for 1.2.0 (what changes on GitHub, what to review, by-hand `gh` procedure).
- `CHANGELOG.md`: entry `1.2.0` with `Upgrade notes`.
- `core/VERSION`: `1.2.0`.
- `core/docs/WORKFLOW.md`: not changed.
- Tests: `tests/priority-migration.test.sh` (new), `tests/static.test.sh` (docs cases).

## Test files per test case

The tests build a stub `gh` on `PATH` (state in files: issues, labels, parents, sub-issue links; a log of mutating calls; switches to refuse a call or fail every read), a stub `claude` (reply and exit status set by environment variables), a local release from the repository (`--repo file://… --ref v1.2.0` style, as `tests/update.test.sh` does) and run the real `core/bin/factory update`.

| TC | File |
|---|---|
| TC-001 to TC-025, TC-027 | `tests/priority-migration.test.sh` |
| TC-026 | `tests/static.test.sh` |
| TC-028 | `tests/priority-migration.test.sh` (release tarball built from the repository, `--summary`) |
| TC-101 to TC-110 (#158) | `tests/priority-migration.test.sh` (new cases appended; TC-110 builds the release tarball as TC-028 does) |

TC-025 relies on `update.sh` failing before the installer runs, so no migration is reached.

## Technical IDs

- **TS-PRIOMIG-001** (`install.sh` trigger: old version, target version, `MIGRATION_RELEASE`): FR-PRIOMIG-001.
- **TS-PRIOMIG-002** (priorities of owner requests, steps 3 and 4, agent contract and validation): FR-PRIOMIG-002, 003, 004, 005, 006, 016.
- **TS-PRIOMIG-003** (`ai-dev` removal, no run touched): FR-PRIOMIG-007, 011.
- **TS-PRIOMIG-004** (AI requests for loose factory work, idempotency, labels): FR-PRIOMIG-008, 009, 010.
- **TS-PRIOMIG-005** (loose issues listed, unchanged): FR-PRIOMIG-013.
- **TS-PRIOMIG-006** (notice, `--summary`, `--dry-run`): FR-PRIOMIG-012, 014.
- **TS-PRIOMIG-007** (failure flows; never an exit code): FR-PRIOMIG-015, 017.
- **TS-PRIOMIG-008** (documentation, changelog, version): FR-PRIOMIG-018.
- **TS-PRIOMIG-011** (`holder()` recognises an AI request by its creation text as well as `Work: #<n>`; exact number boundary): FR-PRIOMIG-021, FR-PRIOMIG-009.

Files for #158: `core/bin/priority-migration.sh` (`holder`, shared creation-text constant used by `open_for`), `tests/priority-migration.test.sh`, `CHANGELOG.md` (entry under the next release). `core/docs/UPDATING.md` and `lib.sh`: not changed.

## Change #157: the update workflow cannot run the ranking agent

Functional: FR-PRIOMIG-019, FR-PRIOMIG-020, UC-PRIOMIG-010. Documentation only.

### Tiers

- **Bash scripts, supervisor, prompts, skills**: not affected. `core/bin/priority-migration.sh` already ends with `no priority` for requests when the agent cannot run; that outcome is what the documentation now explains.
- **Workflow templates**: not affected. `templates/github/workflows/factory-update.yml` gets no `claude` install step or token (out of scope, FR-PRIOMIG non-goal). A later migration that needs an agent in the workflow is a separate issue.
- **Persistence, API contract, components**: not affected. One component, no contract file.
- **Documentation**: affected, below.

### Design

- `core/docs/UPDATING.md`, section `## From 1.1 to 1.2: migration to request priorities`: add a short paragraph (inside the section, after the existing paragraph about the ranking agent) saying, in this order: (1) the `factory-update` workflow cannot run the ranking agent (it installs neither `claude` nor its token); (2) so in a project updated by the workflow, every open request without a priority stays without a MoSCoW label and is listed `no priority`; this is expected; (3) to have the requests ranked, run `factory update` locally with `claude` signed in before merging the update pull request; (4) otherwise label each request listed `no priority` by hand with one MoSCoW label (the existing `gh issue edit` commands); (5) after the merge the migration does not run again, so only labelling by hand remains. Every mention of the agent in the workflow is negated. Existing text of the section is kept; `priority:high` / `priority:low` stay named only in this section.
- `CHANGELOG.md`: new entry `## 1.2.5 — 2026-12-15` above 1.2.4 with `### Changes` (one line: UPDATING.md and upgrade notes explain that the workflow cannot rank) and `### Upgrade notes` saying the same as the section in short form: in the `factory-update` workflow the ranking agent does not run and requests without a priority are listed `no priority`; run `factory update` locally with `claude` signed in before merging the update, or label those requests by hand. The 1.2.0 entry and all others stay byte-identical.
- `core/VERSION`: `1.2.5` (the new entry's version; a release is cut from `core/VERSION` and the changelog).
- Errors, concurrency, compatibility, migrations: none; no data at risk, nothing hard to undo.

### Files to change

- `core/docs/UPDATING.md`
- `CHANGELOG.md`
- `core/VERSION`
- Tests: `tests/priority-migration-docs.test.sh` (new), `tests/priority-migration.test.sh` (one added case).
- `tests/static.test.sh` and the version checks of existing tests must keep passing with 1.2.5 (they check "at least" versions, see 1.2.3).

### Test files per test case

| TC | File |
|---|---|
| TC-001 to TC-011 | `tests/priority-migration-docs.test.sh` (greps on the section extracted by heading up to the next `## `, and on the first changelog entry; case-insensitive; TC-006 and TC-010 compare with `git show main:<file>` when `main` is available in the checkout, else with the literal lines kept in the test) |
| TC-012 | `tests/priority-migration.test.sh` (release tarball built from the repository, install at 1.1.0, real `factory update`, stub `gh`, no `claude`) |

### Technical IDs

- **TS-PRIOMIG-009** (UPDATING.md section: workflow cannot rank, `no priority` expected, local update or hand labelling, nothing after the merge): FR-PRIOMIG-019.
- **TS-PRIOMIG-010** (CHANGELOG 1.2.5 upgrade notes, `core/VERSION`, 1.2.0 entry untouched): FR-PRIOMIG-020.

## Change #156: `ai-dev` removed from pull requests too, one combined count

Functional: FR-PRIOMIG-007, FR-PRIOMIG-022, FR-PRIOMIG-023, UC-PRIOMIG-003. The owner decided (issue #156): the migration removes `ai-dev` from pull requests as well as issues, and the notice gives one combined count. The shipped behaviour (removal from pull requests) stays; the wording and the documentation change. This section supersedes the `ai-dev` wording of step 6, of the `--dry-run` line (`ai-dev would be removed from <n> issues`) and of the notice above.

### Tiers

- **Bash scripts**: affected, `core/bin/priority-migration.sh` notice wording only. Steps 6 logic (issue list, then `gh pr list --state all --label ai-dev --limit 1000`, `gh pr edit --remove-label ai-dev`, failures listed, unreadable pull requests listed) is unchanged. `install.sh`, `lib.sh`, `update.sh`: not changed.
- **Supervisor, prompts, skills, workflow templates**: not affected.
- **Persistence, API contract, components**: not affected. One component, no contract file. No migration; nothing hard to undo beyond what the migration already does.
- **Documentation**: `core/docs/UPDATING.md` (by-hand steps), `CHANGELOG.md`, `core/VERSION`.

### Design

- `core/bin/priority-migration.sh`, section `### The ai-dev label` of the notice (the `AIDEV_DONE` counter already counts issues and pull requests together; it stays the only count, no separate pull request counter):
  - done and not dry run: `- ai-dev was removed from $AIDEV_DONE issues and pull requests.` (also for 1: no singular form).
  - done and dry run: `- ai-dev would be removed from $AIDEV_DONE issues and pull requests.`
  - nothing carried it and no failure line: `- No issue or pull request carried ai-dev.`
  - failure lines (`#<n> failed: ai-dev could not be removed: …`, `pull requests failed: they could not be read: <reason>`) unchanged, after the count line. When the only outcome is failures and the count is 0, no count line is printed, as today.
  - Exactly one line of the entry gives a count (TC-002).
- `core/docs/UPDATING.md`:
  - the `ai-dev` bullet of "From 1.1 to 1.2" (line 205) already says issues and pull requests; it also names open and closed issues and open, closed and merged pull requests.
  - the by-hand block gets a pull request command next to the issue one: `gh pr list --state all -l ai-dev --limit 1000 --json number -q '.[].number' | xargs -r -I{} gh pr edit {} --remove-label ai-dev`; the comment lines say `ai-dev, from every issue (open or closed) and every pull request (open, closed or merged) that carries it`. The issue command keeps `--state all`.
- `CHANGELOG.md`: new entry `## 1.2.8 — 2026-12-20` with `### Changes`: the notice of the priority migration counts issues and pull requests together (`ai-dev was removed from <n> issues and pull requests`, `No issue or pull request carried ai-dev.`), and `UPDATING.md` gives the by-hand command for pull requests. No upgrade notes needed (the 1.2.0 entry and all others stay byte-identical).
- `core/VERSION`: `1.2.8`.
- Spec text of this technical file above (step 2 "pull requests are excluded", step 6, `--dry-run` line) is amended in place to match: step 2 says only issues are read by `gh issue list`; pull requests are read in step 6.
- Errors, concurrency, compatibility: unchanged. Updating from an older release prints the new wording; scripts that parse the old `removed from N issues` line are not known (the notice is for the owner).

### Files to change

- `core/bin/priority-migration.sh` (lines 216-218, the three notice strings)
- `core/docs/UPDATING.md`
- `CHANGELOG.md`
- `core/VERSION`
- Tests: `tests/priority-migration.test.sh` (cases replaced or added for TC-001 to TC-009 and TC-011; the existing cases asserting `removed from N issues` and `No issue carried ai-dev` are updated to the new wording), `tests/priority-migration-docs.test.sh` (TC-010). The stub `gh` of `tests/priority-migration.test.sh` needs pull requests with state (open, merged, closed unmerged), labels, a switch failing `gh pr list` with a reason, and a switch refusing `gh pr edit` / `gh issue edit` for a number. Version checks of existing tests must keep passing with 1.2.8 (they check "at least" versions).

### Test files per test case

| TC | File |
|---|---|
| TC-001 to TC-009, TC-011 | `tests/priority-migration.test.sh` (TC-011 builds the release tarball as the existing end-to-end case does, `--summary s.md`) |
| TC-010 | `tests/priority-migration-docs.test.sh` (the migration section of `core/docs/UPDATING.md`, extracted by heading) |

### Technical IDs

- **TS-PRIOMIG-012** (notice wording: one combined count, dry-run and empty forms, no separate pull request count; failure lines unchanged): FR-PRIOMIG-022, FR-PRIOMIG-007, FR-PRIOMIG-012.
- **TS-PRIOMIG-013** (UPDATING.md by-hand steps and wording for issues and pull requests; CHANGELOG 1.2.8; `core/VERSION`): FR-PRIOMIG-023.

## Change #184: label-definitions exclusion aligned with `ai-dev` removal from pull requests

Functional: FR-PRIOMIG-024 (and the reworded label-definitions bullet of Exclusions). Documentation only; the behaviour shipped by #156 does not change.

### Tiers

- **Bash scripts, supervisor, prompts, skills, workflow templates**: not affected. The script already deletes no label definition and edits no label (`label delete` / `label edit` are never called).
- **Persistence, API contract, components, migrations**: not affected. One component, no contract file; nothing hard to undo, no data at risk.
- **Documentation**: `docs/specifications/priority-migration/functional.md` (already reworded in the specification stage: Exclusions bullet starting `The repository's label definitions:`, FR-PRIOMIG-024). `core/docs/UPDATING.md`: not changed (no shipped behaviour changes). `CHANGELOG.md` and `core/VERSION`: patch release `1.2.10` (every merged change is released; documentation and tests only).
- **Refactoring**: none.

### Design

- The Exclusions bullet says the definitions of `ai-dev`, `priority:high` and `priority:low` are not deleted, and the labels are removed only from issues "and, for `ai-dev`, from pull requests, FR-PRIOMIG-007".
- FR-PRIOMIG-024 states the same as a requirement. IDs up to FR-PRIOMIG-023 keep their numbers.
- A new document test `tests/priority-migration-label-definitions.test.sh` reads `functional.md` with `grep`/`awk` (bullet and requirement found by their lead words, never by line number), and checks each rule on a planted copy in a temporary directory (old wording refused, a bullet missing a label name refused, a contradictory "ai-dev only from issues" line refused). It follows the style of `tests/priority-migration-docs.test.sh`.
- TC-004 and TC-005 are new cases in the existing `tests/priority-migration.test.sh`, section "#184" (its fake `gh` really deletes or renames a definition in `labels.json` on `gh label delete`, `gh label edit` and a REST DELETE or PATCH on `labels/<name>`; the checks look for those calls and GraphQL `deleteLabel`/`updateLabel`, and a planted-call case proves they fail when a definition is deleted or renamed); TC-006 runs the existing `priority-migration-docs.test.sh` and `priority-migration-traceability.test.sh`, which are not edited.

### Files to change

- `docs/specifications/priority-migration/functional.md` (done by the specification stage; no code stage edit needed).
- `docs/specifications/priority-migration/technical.md` (this section).
- `CHANGELOG.md`, `core/VERSION` (release `1.2.10`).
- Tests: `tests/priority-migration-label-definitions.test.sh` (new, added to `tests/run.sh`); `tests/priority-migration.test.sh` (section "#184").

### Test files per test case

| TC | File |
|---|---|
| TC-001 to TC-003 | `tests/priority-migration-label-definitions.test.sh` |
| TC-004, TC-005 | `tests/priority-migration.test.sh` (section "#184") |
| TC-006 | `tests/priority-migration-docs.test.sh`, `tests/priority-migration-traceability.test.sh` (existing, run by `tests/run.sh`) |

### Technical IDs

- **TS-PRIOMIG-014** (label-definitions exclusion and FR-PRIOMIG-024 wording; migration deletes no label definition; priority labels removed from issues only, `ai-dev` from issues and pull requests): FR-PRIOMIG-024, FR-PRIOMIG-007.

## Manual follow-ups

- Optional, not done: install `claude` and pass its token in `templates/github/workflows/factory-update.yml` so that later migrations can use an agent in the workflow (#157 suggestion). Needs a token secret decision by the owner.

- `factory update` of 1.1.0 uses the installed `update.sh`, so the notice appears under "What the installer did" of the summary, not as its own section. Later updates can lift it into the summary body; not needed now.
- A project that updates by hand with `install.sh` directly gets the same migration (same trigger).
