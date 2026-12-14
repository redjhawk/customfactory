# Preparing a request: technical specification

Functional specification: [functional.md](functional.md). Test cases: `docs/changes/2026-12-13-2011-issue-93-89-ask-for-the-priority-the-documentati/testcases.md`.

## Tiers

- **Skill text** (`skills/factory-request/SKILL.md`): changed.
- **Bash scripts** (`install.sh`, `core/bin/doctor.sh`): changed. `core/bin/tickets.sh`: not affected, see below.
- **Supervisor** (`core/bin/supervisor.mjs`): not affected; it already reads priorities (FR-QUEUEPRIO).
- **Prompts** (`core/prompts`): not affected.
- **Evals** (`evals/`): changed.
- **Documentation**: `docs/OPERATING.md`, `README.md`, `CHANGELOG.md`.
- **API contract**: none. No component boundary: the change stays in one repository of the factory itself.
- **Schema, data, migrations**: none. Labels are created, never edited or deleted; rollback is deleting the four labels by hand. No refactoring.

## Design

### The skill

All changes are text, in `skills/factory-request/SKILL.md`. The installed copies under `.agents/skills/` and `.claude/skills/` come from the installer and are not edited by hand (functional exclusion).

1. **Interview** (section 2, "Interview in rounds") becomes an interview one question per message. Drop the frontier-in-one-round instruction. Keep the design tree: pick the next undecided question whose prerequisites are settled, ask only that one, with its options and recommended answer worded so that "yes" accepts it, then wait. Keep "look facts up instead of asking" and "ask only about what the user observes and decides". Keep the question block, with one question (no numbering across a round).
2. **Priority question**: a required question of the interview, asked as any other: options `must`, `should`, `could`, `wont`, a recommendation and its reason. The final issues shown before creation state the request's priority.
3. **Request label**: section 5 gets the request created with `--label type:request --label priority:<level>`. The skill creates `priority:<level>` first when missing (`gh label create priority:<level> --color BFD4F2 --description "The priority of a request (MoSCoW)"`, no `--force`, so an existing label stays), like the `type:` labels. Use cases get only `type:use-case`; the text says use cases carry no priority label. When adding the label fails, the report names the label to add by hand (`gh issue edit <n> --add-label priority:<level>`) and creation of the use cases goes on.
4. **Template**: insert after `**Out of scope**` and before `**Depends on**`:
   ```
   **Documentation**
   - <User documentation the change updates and what each must say, or "none" with the reason.>
   - <CHANGELOG.md entry the change adds.>
   ```
   Section 4 states that no use case is written without it.
5. **Launching**: the intro sentence ("The factory works alone from the moment an issue gets its label") is reworded: it must not contain `ai-dev`, `FACTORY_LABEL` or "factory label" (the case-insensitive search of TC-010). Section 5's last paragraph keeps the supervisor's queue and `factory run <n>` / dispatch sentence, and states it without any phrase that says a label starts the factory. Also update the front matter `description` so it lists the priority and the documentation.

### `factory doctor`

In `core/bin/doctor.sh`, in the `gh auth status` block of the Repository section, which already reads `labels`, loop over `must should could wont`:

- label `priority:<l>` in `$labels` → `ok "label priority:<l> exists (request priority)"`; no call.
- missing → `gh label create "priority:<l>" --color BFD4F2 --description "The priority of a request (MoSCoW)"` (no `--force`: never touches an existing label); on success `ok "label priority:<l> created (request priority)"`, on failure `warn "label priority:<l> could not be created (gh label create priority:<l>)"`. The loop never exits the script, so later checks run.
- `gh` absent or not authenticated: the block is skipped as today (no label created, the existing "gh is not authenticated" warning stands).

The label list is read once before the loop; an unreadable list yields empty `labels` and each create is attempted (an existing label then makes `gh label create` fail with a warning, never an edit). Idempotent: a second run only reports presence.

### The installer

In `install.sh`, after the report and before the final summary, only when `DRY = 0` (and never in uninstall, which exits earlier), call `create_priority_labels`:

```
create_priority_labels() {
  local l existing failed=0
  command -v gh >/dev/null && gh auth status >/dev/null 2>&1 && gh repo view >/dev/null 2>&1 || failed=1
  if [ "$failed" = 0 ]; then
    existing=$(gh label list --limit 1000 --json name -q '.[].name' 2>/dev/null) || failed=1
  fi
  for l in must should could wont; do
    [ "$failed" = 0 ] || break
    grep -qxF "priority:$l" <<<"$existing" ||
      gh label create "priority:$l" --color BFD4F2 --description "The priority of a request (MoSCoW)" >/dev/null 2>&1 || failed=1
  done
  [ "$failed" = 0 ] || say "note: the priority labels were not created (needs gh authenticated for the project's GitHub repository); factory doctor creates them"
}
```

(The shape is indicative; the implementation keeps these rules.) Rules: it runs in the target directory (the script has done `cd "$TARGET"`), so `gh` resolves the project's repository from its remote; it never lets a failure change the exit code (always exit 0); it prints exactly one note line on any failure (no `gh`, not authenticated, no GitHub remote, create refused), none on success; an existing label is never recreated or edited; a rerun creates nothing. The installer stays self-contained: it does not source `core/bin/lib.sh`.

Compatibility: tests that run the installer with no `gh` on PATH now see the one extra note line; none asserts on the full output. The note line is not a report entry, so the `done:` summary counts are unchanged.

### `factory tickets`

Not affected. `core/bin/tickets.sh:96` creates use cases with only `--label "$TYPE_USE_CASE"`, and nothing edits labels afterwards. TC-017 locks this behaviour in a test, so a later change cannot add a priority silently.

### Evaluation

`evals/scenarios/skill-request-writes-issues/scenario.sh`: the prompt tells the owner to answer `should` to the priority question (so the scenario checks the chosen level, not just any), and `check()` additionally asserts, by structural checks on the files:

- the request file's `Labels:` line has exactly one `priority:` label, `priority:should`;
- no use case file's `Labels:` line contains `priority:`;
- in each use case, the `**Documentation**` heading is on a line before `**Depends on**` (a helper compares `grep -n` line numbers), and it exists;
- the bullets between those two headings name the changelog entry, and at least one other bullet names the user documentation or says `none` followed by its reason (a bare `none` fails).

The checks live in functions that a static test can exercise against fixture files (violating and conforming), so TC-018 and TC-019 run offline.

### Documentation

- `docs/OPERATING.md`: in "Giving it work", say that `/factory-request` asks the request's priority (`must`, `should`, `could`, `wont`) one question at a time and labels the request with it, that use cases carry none, and that the installer and `factory doctor` create the four labels. Replace the `priority:high` / `priority:low` bullet (line 15) by the MoSCoW labels, consistent with FR-QUEUEPRIO, and remove every mention of `priority:high` and `priority:low`.
- `README.md` (step 6 of the installation): add the priority question and label, and that the installer and `factory doctor` create the four labels.
- `CHANGELOG.md` and `core/VERSION`: a minor release, `1.1.0` (new skill behaviour and labels), with a `## 1.1.0 — <date>` section at the top, an upgrade note to run `factory doctor` for the labels, and "Changes" entries that mentions the priority question, the `priority:*` labels created by the installer and `factory doctor`, one question per message and the Documentation section of the use case template.

## Files to change

| File | Change |
|---|---|
| `skills/factory-request/SKILL.md` | the skill changes above |
| `core/bin/doctor.sh` | create and report the four priority labels |
| `install.sh` | `create_priority_labels` |
| `evals/scenarios/skill-request-writes-issues/scenario.sh` | priority and Documentation checks |
| `docs/OPERATING.md`, `README.md`, `CHANGELOG.md` | documentation above |
| `tests/static.test.sh`, `tests/setup.test.sh`, `tests/install.test.sh`, `tests/tickets.test.sh` | tests below |

Manual follow-up: the copies of the skill in this repository's own `.agents/skills/` and `.claude/skills/` (outside the paths the code stages may edit) are refreshed by `install.sh` or by the owner; no test depends on them except TC-023, which installs into a temp project from the source tree.

## Test files per test case

| TC | Implemented in |
|---|---|
| TC-001, TC-002, TC-003, TC-005, TC-007, TC-008, TC-010 | `tests/static.test.sh` (text of `skills/factory-request/SKILL.md`) |
| TC-004, TC-006, TC-009, TC-019 | `evals/scenarios/skill-request-writes-issues/` (model-driven, run by `evals/run.sh`, not offline); TC-019's checker part also in `tests/static.test.sh` against fixtures |
| TC-011, TC-012, TC-013 | `tests/setup.test.sh` (doctor, stub `gh`) |
| TC-014, TC-015, TC-016 | `tests/install.test.sh` (stub `gh`) |
| TC-017 | `tests/tickets.test.sh` |
| TC-018 | `tests/static.test.sh` (text of the scenario) |
| TC-020, TC-021, TC-022 | `tests/static.test.sh` (text of `docs/OPERATING.md`, `README.md`, `CHANGELOG.md`) |
| TC-023 | `tests/install.test.sh` (installer then doctor, stub `gh`) |

The stub `gh` of the tests records every call and keeps a label store; it answers `auth status`, `repo view`, `label list` and `label create` (refusing the labels a test names). Each test uses a temp project and puts the stub first on PATH.

## Technical requirements

- **TS-REQPREP-001** (FR-REQPREP-001, 004): the interview section asks one question per message, with options and a recommendation, waits for the answer, and includes the priority question with the four options.
- **TS-REQPREP-002** (FR-REQPREP-002, 003): the publish section creates the request with exactly one `priority:<level>` label (creating it when missing, without `--force`), shows the priority in the issues before creation, gives use cases only `type:use-case`, and reports a failed label by hand.
- **TS-REQPREP-003** (FR-REQPREP-005, 006): the template gains the `**Documentation**` section between `**Out of scope**` and `**Depends on**`; the text forbids a use case without it.
- **TS-REQPREP-004** (FR-REQPREP-007): the skill contains no `ai-dev`, `FACTORY_LABEL` or "factory label"; it says the queue launches the use cases and gives dispatch and `factory run <n>`.
- **TS-REQPREP-005** (FR-REQPREP-008): `doctor.sh` creates missing priority labels without `--force`, reports each, warns with the command on failure and goes on.
- **TS-REQPREP-006** (FR-REQPREP-009): `install.sh` creates missing priority labels after installing its files, always exits 0 and prints one note line on any failure.
- **TS-REQPREP-007** (FR-REQPREP-010): `tickets.sh` stays as it is, covered by a test.
- **TS-REQPREP-008** (FR-REQPREP-011): the scenario checks the priority label of the request, none on the use cases, and the order of Documentation and Depends on.
- **TS-REQPREP-009** (FR-REQPREP-012): `docs/OPERATING.md`, `README.md` and `CHANGELOG.md` say what the functional specification lists.

## Risks

- A model may still ask two questions in one message: the skill text and the eval (TC-006) are the only guard; a deterministic check is not possible.
- The installer's note is the only signal of a failed label creation: it is one line, by design (FR-REQPREP-009).
