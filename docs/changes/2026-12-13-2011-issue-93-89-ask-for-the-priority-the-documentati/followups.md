# Follow-ups of #93

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Evaluate the one-question-per-message interview of /factory-request

Issue: https://github.com/redjhawk/customfactory/issues/154

**Problem**: TC-006 (FR-REQPREP-004) is mapped to `evals/scenarios/skill-request-writes-issues/` in `docs/specifications/request-preparation/technical.md:106`. The scenario runs unattended through `skill_agent` (`evals/lib.sh:127`), a single `claude -p` call, so it never sees an interview message. The only coverage is the static text check at `tests/static.test.sh:401`.

**Suggested work**: add multi-turn support to `evals/lib.sh` (for example `--resume` with scripted owner answers, keeping each assistant message). Then add a scenario with a need that has three open decisions. It asserts that each message holds exactly one ❓ question with one ➡️ recommendation, that the next question comes only after the answer, and that one of the questions is the priority question. If that cannot be done, record in the test case catalogue that TC-006 is covered only by the static check.

**If left as is:** A change to the skill or the model that makes /factory-request ask several questions in one message again (FR-REQPREP-004) passes every test and evaluation, because nothing observes the interview messages.

## R1-03 Problem**: the priority label definition (levels must/should/could/wont, colour `BFD4F2`,

**Problem**: the priority label definition (levels must/should/could/wont, colour `BFD4F2`, description `The priority of a request (MoSCoW)`) is repeated in `install.sh:338-346` (`create_priority_labels`) and `core/bin/doctor.sh:114-122`.

**Suggested work**: keep one definition, for example a small helper in `core/lib` that both source, or have the installer run doctor's label step. Changing a level or the colour then takes one edit.

## R1-05 Problem**: `tests/static.test.sh:476-479` ("#93 TC-009 (offline part)") repeats TC-019's c

**Problem**: `tests/static.test.sh:476-479` ("#93 TC-009 (offline part)") repeats TC-019's conforming fixture and then checks the fixture it wrote itself, so it cannot fail on a defect in the scenario's `documented()`.

**Suggested work**: replace it with fixtures that `check()` must reject, now that `documented()` checks what the section holds (R1-02): a Documentation section that is empty, one with no changelog entry, and one that says `none` with no reason.

## R2-01 Problem**: `documentation_listed` in `evals/scenarios/skill-request-writes-issues/scenario

**Problem**: `documentation_listed` in `evals/scenarios/skill-request-writes-issues/scenario.sh:32` filters user-documentation bullets by keyword (`grep -vi 'changelog'`). A conforming `- none: the change only adds a CHANGELOG.md entry, no user-facing page` bullet is dropped, and the section fails with "names no user documentation".

**Suggested work**: count bullets instead of filtering them. Require at least one bullet that mentions the changelog and at least two bullets in total. Keep the bare-`none` rejection on every bullet. Optionally add an offline fixture for this case in `tests/static.test.sh`.
