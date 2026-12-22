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
| TC-004, TC-009, TC-019 | `evals/scenarios/skill-request-writes-issues/` (model-driven, run by `evals/run.sh`, not offline); TC-019's checker part also in `tests/static.test.sh` against fixtures |
| TC-006 | `evals/scenarios/skill-request-interview/` (the multi-turn interview, model-driven, run by `evals/run.sh`, not offline); the turn checks in `tests/interview.test.sh` (offline, fixtures); the offline text check of the skill kept in `tests/static.test.sh` |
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

- A model may still ask two questions in one message: the skill text and the `skill-request-interview` scenario (TC-006) are the guard; a deterministic check on a real model is not possible. The scenario plays the interview over several turns and `tests/interview.test.sh` checks the turn rules offline (issue #154, below). `skill-request-writes-issues` is a single call and does not guard this rule.
- The installer's note is the only signal of a failed label creation: it is one line, by design (FR-REQPREP-009).

# Evaluating the interview (issue #154)

Test cases: `docs/changes/2026-12-20-2141-issue-154-89-93-evaluate-the-one-question-per-mes/testcases.md` (TC-001 to TC-021 there; the numbers below are those of that file, not the TC-006 above).

## Tiers (issue #154)

- **Evals** (`evals/`): changed. A multi-turn helper, a new scenario, `evals/README.md`.
- **Bash scripts under `core/bin`, installer, supervisor, prompts**: not affected.
- **Skill text** (`skills/factory-request/SKILL.md`): one paragraph added, on the owner's request after the first CI run of the evaluation (a closing confirmation with ➡️ and no ❓): every message that asks the owner something, the closing confirmation of the shared understanding included, is one ❓ question with its ➡️ recommendation; a message that asks nothing carries no ➡️. The paragraph adds no second message block, so TC-006 of #93 still finds exactly one.
- **Tests** (`tests/`): changed. A new offline test file, additions to `tests/static.test.sh`, and the test list of `tests/run.sh`.
- **API contract, schema, data, migrations**: none. No refactoring. No component boundary.

## Design (issue #154)

### `evals/interview.sh`: the session player and the turn checks

One new file, used two ways: sourced by the scenario, and run directly by the offline tests (`bash evals/interview.sh play ...`, `bash evals/interview.sh check <transcript>`). It dispatches on its first argument only when run directly (`[ "${BASH_SOURCE[0]}" = "$0" ]`). It does not source `evals/lib.sh`: it needs only `bash`, `jq`, `grep` and the session command, so the tests run it without a model.

**Transcript format** (a Markdown file, one section per message, in order):

```
=== assistant 1
<text of one assistant message>
=== owner 1
yes
=== assistant 2
<text>
=== assistant 2
<text of a second message of the same turn>
=== owner 2
yes
=== assistant 3
<closing message>
```

The number after the role is the turn. A turn is every `assistant` section with that number; `owner N` is the answer that ends turn N. A section runs to the next `=== ` line. Fixtures and the player write exactly this format.

**`interview_check <transcript>`** (prints one `FAIL: turn <n>: <reason>` or `FAIL: <reason>` line per defect, never stops at the first, exit 1 when any, 0 and `ok: <q> question turns` otherwise):

1. Group assistant text by turn. No assistant section → `FAIL: no turns`, exit 1 (missing or empty file included).
2. For each turn count the characters ❓ (`q`) and ➡️ (`r`) over the whole turn text (`grep -o … | wc -l`; the count is over the turn, not per message).
   - `q = 0` and `r > 0` → `turn n: recommendation without question`.
   - `q > 1` → `turn n: more than one question (q)`.
   - `q ≥ 1` and `r = 0` → `turn n: question without recommendation`.
   - `q = 1` and `r > 1` → `turn n: more than one recommendation (r)`.
   - A turn with `q ≥ 1` is a question turn.
3. Fewer than three question turns → `fewer than three question turns (k)`.
4. No question turn whose text contains each of `must`, `should`, `could`, `wont` as a whole word, case-insensitive → `no priority question`. A turn naming only some of them does not count.

A turn without ❓ in the middle of the session is not an error by itself (the player never produces one; a recorded one is checked by the rules above).

**`interview_play <workdir> <first message>`**: plays the session and writes `<workdir>/transcript.md`.

- Session command: `${INTERVIEW_CLAUDE:-claude}`, called as `claude -p <message> --model $MODEL --effort $EFFORT --max-turns $MAX_TURNS --allowedTools Read,Glob,Grep --output-format stream-json --verbose`, with `--resume <session id>` from turn 2 on. The defaults for `MODEL`, `EFFORT`, `MAX_TURNS` match `evals/lib.sh` (`claude-opus-5-5`, `medium`, `80`) when unset. It runs with the same environment scrub as `skill_agent` (`env -u GH_TOKEN -u GITHUB_TOKEN CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`). Tests set `INTERVIEW_CLAUDE` to a stub script, so no `claude` is needed on PATH.
- Output contract the stub honours (stream-json, one JSON object per line): `{"type":"assistant","session_id":"<id>","message":{"content":[{"type":"text","text":"…"}]}}` for each assistant message and a final `{"type":"result","session_id":"<id>",…}`. The player takes each `assistant` line's text blocks (`.message.content[] | select(.type=="text") | .text`) as one message, in order, and the session id from the first line of each call that carries one (the next call resumes the id of the last call; turn 1 must yield one). The raw output of each call is kept in `<workdir>/session-<turn>.jsonl` (and stderr in `.err`).
- Loop: turn 1 sends the first message; after each turn, when its text holds no ❓ the session ends; otherwise the owner answer `yes` is appended (`=== owner <n>`) and sent with `--resume`, up to 12 answers (the 13th turn is played, then the loop ends with no 13th answer). The transcript is written after every turn, so a partial transcript survives a failure.
- Infrastructure error: a call that exits non-zero, a turn with no assistant message, or a call that yields no session id on turn 1 → one line `INFRA: <what>` on stderr and return 99 (the status `evals/run.sh` maps to infra, exit 2). The partial transcript stays. The check does not run.

### The scenario `evals/scenarios/skill-request-interview/scenario.sh`

`COVERS="skill:factory-request"`, with `setup() { fixture_shop; G switch -q main; }` (as `skill-request-writes-issues`), `act()` and `check()` defined as `name() {` at line start (the static test requires it). It sources `$EVALS_DIR/interview.sh`.

- `act`: `interview_play "$EVAL_RUN_DIR" "<first message>"` (the session itself runs in the repository, the current directory), where the first message is `/factory-request` followed by a need about the shop with exactly three open functional decisions and no priority, for example: shoppers want to save their cart for later; open decisions: how long a saved cart is kept, whether a saved cart can be shared, and what happens to a saved line whose item was removed from the shop. Wording of the need is the scenario's; the three decisions are not answered in it. The prompt states that the session is unattended only through the scripted answers; it adds no instruction about the number or form of the questions (the skill must produce them).
- `check`: `interview_check transcript.md`, run in `$REPO` as the runner does; the transcript path is the absolute one the `act` step recorded (`$EVAL_RUN_DIR/transcript.md`). Its first `FAIL:` line becomes the run's reason (the runner already greps `FAIL`).
- The results keep the transcript: the run folder `evals/results/<stamp>/skill-request-interview/<n>/` holds `transcript.md` and the session logs.
- `MIN_PASS` is not set (default 0.8: a non-deterministic model).

### Documentation

`evals/README.md` gets a section "Multi-turn scenarios": the scripted owner answer `yes`, the same session resumed across turns (`--resume`), the stop at the first turn without ❓ or after 12 answers, the `transcript.md` format and where it lands in the results, the `INTERVIEW_CLAUDE` stub for offline tests, and the name `skill-request-interview` in the list of scenarios. `CHANGELOG.md`: a minor entry (1.3.0) for the skill's closing confirmation and the interview evaluation.

## Files to change (issue #154)

| File | Change |
|---|---|
| `evals/interview.sh` | new: `interview_check`, `interview_play`, dispatch |
| `evals/scenarios/skill-request-interview/scenario.sh` | new scenario |
| `evals/README.md` | section on multi-turn scenarios, scenario in the list |
| `skills/factory-request/SKILL.md` | the closing confirmation is a ❓ question with its ➡️; no ➡️ without ❓ |
| `CHANGELOG.md` | entry |
| `tests/interview.test.sh` | new offline tests (TC-001 to TC-017) |
| `tests/fixtures/interview/*.md` | recorded transcripts: `conforming`, `three-turns`, `two-in-message`, `two-in-turn`, `no-recommendation`, `no-priority`, `two-question-turns`, `recommendation-in-closing`, `two-recommendations`, `several-defects`, `empty` |
| `tests/static.test.sh` | TC-018, TC-020, TC-021 |
| `tests/run.sh` | add `tests/interview.test.sh` to the test list (TC-012); `evals/*.sh` is already in the syntax and shellcheck globs |

The fixtures do not match the locked test-file pattern; the tests stage creates them with the test file. `tests/run.sh` does not match the pattern either, but `FACTORY_LOCKED_EXTRA` in `.factory/config.sh` locks it, so the tests stage adds the `run.sh` entry too. No manual follow-up: every path is in the editable set.

## Test files per test case (issue #154)

| TC | Implemented in |
|---|---|
| TC-001 to TC-011 | `tests/interview.test.sh`: runs `bash evals/interview.sh check tests/fixtures/interview/<fixture>.md` and asserts exit status and the `FAIL:` lines (turn number and reason text) |
| TC-012 | `tests/interview.test.sh` runs with `PATH` stripped of any `claude` (a temp bin first with a `claude` that fails the test if called) and asserts no call; plus the entry in `tests/run.sh`, asserted by a grep in `tests/static.test.sh` |
| TC-013 to TC-017 | `tests/interview.test.sh`: a stub script as `INTERVIEW_CLAUDE` (keeps a call log with its arguments, answers from a per-call script of messages), then `bash evals/interview.sh play <tmp> "<message>"`, asserting the call log (`--resume` with the same id, number of answers), the exit status (99 for TC-016) and `transcript.md`. TC-017 pipes the stub's transcript into `check` |
| TC-018 | `tests/static.test.sh`: `evals/run.sh --list` shows `skill-request-interview` with `skill:factory-request`, and the existing `--setup-only` run builds its fixture |
| TC-019 | `evals/run.sh skill-request-interview` (real model, not offline) |
| TC-020, TC-021 | `tests/static.test.sh`: text of `evals/README.md` and the scenario directory |

## Technical requirements (issue #154)

- **TS-REQPREP-010** (FR-REQPREP-014, 016): `interview_check` applies the rules above to a transcript file, counting ❓ and ➡️ over the whole turn, reporting every failure with turn and reason, and failing on an empty transcript without a crash.
- **TS-REQPREP-011** (FR-REQPREP-013, 015): `interview_play` runs one resumed session, answers `yes` after each turn with a ❓, stops at the first turn without ❓ or after 12 answers, and writes the transcript turn by turn after every turn.
- **TS-REQPREP-012** (FR-REQPREP-015): a failing or non-resumable call returns 99 with an `INFRA:` line; the partial transcript is kept.
- **TS-REQPREP-013** (FR-REQPREP-013, 014): the scenario `skill-request-interview` plays the three-decision need and checks the transcript with `interview_check`.
- **TS-REQPREP-014** (FR-REQPREP-016): `tests/interview.test.sh` runs the checks and the player offline, against fixtures and a stub session command, and is in `tests/run.sh`.
- **TS-REQPREP-015** (FR-REQPREP-017): `evals/README.md` describes the multi-turn scenarios and names the new scenario.

## Risks (issue #154)

- The stream-json shape of `claude -p` (message and session id fields) is an assumption of the player; the stub encodes the same shape, so a change in the CLI is caught only by TC-019 (real run) as an infrastructure error, never as a false pass.
- A model that never asks a ❓ ends the session at turn 1; the check then fails with "fewer than three question turns" and "no priority question", which is the intended signal.
- Cost: one session of up to 13 calls per run (about the cost of `skill-request-writes-issues`); `evals/run.sh --changed` picks it whenever `skills/factory-request/` changes.

# Recording the closing-confirmation rule (issue #192)

Test cases: `docs/changes/2026-12-22-0741-issue-192-93-154-record-the-closing-confirmation/testcases.md` (TC-001 to TC-008 there; the numbers below are those of that file).

## Tiers (issue #192)

- **Documentation** (`docs/specifications/request-preparation/functional.md`): changed, already written by the specification stage: FR-REQPREP-004 states the closing-confirmation rule, the "One question per message" section states it, and the Exclusions line for #154 says it adds that one paragraph.
- **Skill text** (`skills/factory-request/SKILL.md`): not affected. The paragraph at line 27 already exists (added by #154) and stays as it is.
- **Evals, `evals/interview.sh`, bash scripts, supervisor, prompts**: not affected. The behaviour is already enforced by `interview_check` ("recommendation without question") and the existing fixtures.
- **Tests** (`tests/`): changed. Four offline text checks added to `tests/static.test.sh`.
- **API contract, schema, data, migrations**: none. No refactoring. No component boundary. No manual follow-up: every path is in the editable set.

## Design (issue #192)

Four checks in `tests/static.test.sh`, which already reads the skill and the specification files. Expected values are literal strings, never recomputed from the documents. Each check extracts its text by heading or requirement ID, so text elsewhere in the file does not satisfy it.

- **TC-001**: the line of `functional.md` starting with `- **FR-REQPREP-004**` contains `closing confirmation` and a message that asks nothing carrying no ➡️ (literal `carries no ➡️`).
- **TC-002**: the section "One question per message" (from its heading to the next heading of the same or higher level) contains the literal `❓ **Shared understanding**:` and `never comes without its ❓` (or the equivalent literal the functional text uses; the check uses the phrase present in the section).
- **TC-003**: the whole of `functional.md` contains no `changes no text of the skill`; its Exclusions section has a line with `#154 adds one paragraph` that also names `skill-request-writes-issues` and `TC-006`.
- **TC-004**: `skills/factory-request/SKILL.md` has exactly one line with `❓ **Shared understanding**` that also holds `➡️` and `a ➡️ never comes without its ❓`; the existing one-message-block check stays.

TC-005 to TC-007 are covered by `tests/interview.test.sh` as it is (fixtures `recommendation-in-closing`, `conforming`, and the two-question/two-recommendation fixtures). TC-008 is the model-driven `skill-request-interview` scenario. None of them changes.

## Files to change (issue #192)

| File | Change |
|---|---|
| `docs/specifications/request-preparation/functional.md` | done in the specification stage |
| `tests/static.test.sh` | TC-001 to TC-004 |

## Test files per test case (issue #192)

| TC | Implemented in |
|---|---|
| TC-001, TC-002, TC-003, TC-004 | `tests/static.test.sh` |
| TC-005, TC-006, TC-007 | `tests/interview.test.sh` (existing) |
| TC-008 | `evals/scenarios/skill-request-interview/` (existing, model-driven, not offline) |

## Technical requirements (issue #192)

- **TS-REQPREP-016** (FR-REQPREP-004): `functional.md` states the closing-confirmation rule on the FR-REQPREP-004 line and in "One question per message", and no longer says #154 changes no skill text; `tests/static.test.sh` checks these literals.
- **TS-REQPREP-017** (FR-REQPREP-004): the skill keeps exactly one closing-confirmation paragraph and one message block; `tests/static.test.sh` and the existing turn checks guard it.

## Risks (issue #192)

- The text checks are tied to literal phrases; rewording the specification requires updating them, which is the intended guard against dropping the rule silently.
