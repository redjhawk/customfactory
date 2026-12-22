# Preparing a request: priority, documentation and one question at a time

## Purpose

The supervisor launches only use cases of a request with a priority (FR-QUEUEPRIO-001), yet nothing that prepares a request sets one, and nothing creates the priority labels in a new project. The `/factory-request` session also asks a whole round of questions at once, writes use cases that say nothing about the documentation they change, and still speaks of the factory label that #92 removed. Every request prepared with the owner must leave the session with its priority, every use case must say what documentation it changes, and the owner answers one question at a time. Use case 4 of #89 (issue #93).

## Actors

- **Owner**: runs `/factory-request`, answers its questions, approves the slices and the issues; installs the factory and runs `factory doctor`.
- **`/factory-request` skill**: the design session that interviews the owner and creates the request and its use cases.
- **Installer and `factory doctor`**: prepare a project, including its GitHub labels.
- **`factory tickets`**: splits a request into use cases without the interview.

## Definitions

- **Priority labels**: `priority:must`, `priority:should`, `priority:could`, `priority:wont` (glossary: Priority).
- **Documentation section**: the `**Documentation**` section of a use case (glossary).
- **Interview turn**: everything the skill says between two owner answers (glossary).
- **Question turn**: an interview turn that holds at least one ❓ question.
- **Priority question**: a question that names the four levels `must`, `should`, `could` and `wont`.
- **Maintainer**: whoever runs the factory's behavioural evaluations (`evals/run.sh`) and offline tests (`tests/run.sh`).

## Scope

- The `/factory-request` skill (`skills/factory-request/SKILL.md`): the priority question, the priority label of the request, one question per message, the Documentation section of the use case template, how its use cases are launched.
- Creation of the four priority labels by the installer and by `factory doctor`.
- `factory tickets`: no priority label on the use cases it creates.
- The skill's evaluation, `docs/OPERATING.md` and `README.md` where they describe preparing a request, and `CHANGELOG.md`.
- An evaluation of the interview itself (issue #154): a session of several interview turns, where a scripted owner answers each question, and checks of every turn.

## Exclusions

- Labelling requests that already exist (the migration use case of #89).
- The priority of AI requests (FR-AIREQ) and how the supervisor reads priorities (FR-QUEUEPRIO): unchanged.
- The use cases that `factory tickets` writes keep their current sections; only the skill's use case template gets the Documentation section.
- The installed copies of the skill under `.agents/skills/` and `.claude/skills/` are refreshed by installing or updating the factory, not edited by hand.
- Issue #154 adds one paragraph to the skill, the closing-confirmation rule (see "One question per message"), at the owner's request after the first run of the interview evaluation; it changes no other text of the skill. It does not change the evaluation that publishes the issues (`skill-request-writes-issues`) nor the offline text check of the message block (TC-006, offline part): both stay, and the skill still has exactly one message block.
- Issue #192 changes no skill text and no evaluation. Besides this specification, it adds use case UC-REQPREP-014 and offline text checks of this specification in `tests/static.test.sh`.
- The interview evaluation does not slice or publish issues: it stops when the interview ends.

## Behaviour

### The priority of the request

- During the interview, `/factory-request` asks the owner the priority of the request as one of its questions: the options `must`, `should`, `could` and `wont`, with its recommended level and why.
- When it creates the request, it adds the one priority label the owner chose (`priority:should` when the owner answered `should`). It creates that label first when it is missing, and leaves an existing label as it is.
- The use cases it creates carry no priority label.
- The final issues it shows before creating them state the request's priority.

### One question per message

- Each message of the interview asks exactly one question, with the options the skill sees and its recommended answer, worded so that "yes" accepts the recommendation.
- The skill waits for the owner's answer before asking the next question. A need with three open decisions gives three messages, one question each.
- Every message that asks the owner something, until the issues are published, is one ❓ question with its ➡️ recommendation, the closing confirmation included: after summarising the decisions, the skill asks the owner to confirm the shared understanding as a ❓ question (`❓ **Shared understanding**: …`) and recommends confirming it.
- A message that asks the owner nothing (a summary, a report) carries no ➡️ recommendation: a ➡️ never comes without its ❓.
- The skill still asks only about what the user observes and decides, and still looks facts up instead of asking.

### The Documentation section

- The use case template of the skill has a `**Documentation**` section, placed after `**Out of scope**` and right before `**Depends on**`.
- It lists the user documentation the change updates and what each must say, or `none` with the reason; and the changelog entry the change adds.
- The skill writes no use case without a Documentation section.

### Launching the use cases

- The skill never mentions the factory label nor tells the owner to add a label to start the factory.
- It says that the use cases it created are launched by the supervisor's queue, and how to launch one by hand: dispatch the factory workflow with its number, or run `factory run <n>`.

### The priority labels of a project

- `factory doctor`, with `gh` authenticated, creates each of the four priority labels that is missing on the project's GitHub repository and reports it; a label that exists is reported as present and left unchanged (colour and description included).
- The installer creates the four priority labels that are missing, under the same rule, when `gh` is authenticated for the project's GitHub repository.
- `factory tickets` adds no priority label to the use cases it creates.

### Evaluating the interview (issue #154)

The maintainer runs the evaluations of the `factory-request` skill (`evals/run.sh`, or only those covering a changed skill). Besides the scenario that publishes the issues, an interview scenario now plays a real interview:

- The owner's first message is `/factory-request` with a need about the evaluation's shop that leaves three functional decisions open and says nothing about the priority.
- After each interview turn the scripted owner answers `yes` (accepting the recommendation), and the same session goes on with that answer, as a person typing in the same conversation would.
- The session ends at the first interview turn that holds no ❓ question (the interview is done), or after 12 owner answers, whichever comes first. Then the checks run.
- The checks read every assistant message of every turn, not only the last message of a turn:
  - each question turn holds exactly one ❓ question and exactly one ➡️ recommendation, so no turn asks a second question before the owner answered the first;
  - a turn without a ❓ question holds no ➡️ recommendation;
  - the session has at least three question turns;
  - one of the question turns asks the priority question.
- A failed check prints which turn failed and why (for example "turn 2 holds 2 questions"), like the other evaluations.
- The evaluation's results keep the transcript of the session, turn by turn: every assistant message and each owner answer, in order, so the maintainer can read why a run passed or failed.
- The offline tests (`tests/run.sh`) run the same turn checks against recorded transcripts without any agent: a conforming transcript passes, and each of these fails with its reason: two questions in one message; two questions in two messages of the same turn; a question without a recommendation; no priority question; fewer than three question turns.
- `evals/README.md` says how a scenario plays a session of several turns with scripted owner answers.

### Where the one-question rule is guarded (issue #186)

A maintainer who changes or trims an evaluation, or audits coverage, reads the test-case mapping of this subject (`docs/specifications/request-preparation/technical.md`) to find what guards each requirement. The rule of one question per message (FR-REQPREP-004, TC-006 of #93) is guarded by the interview evaluation and its offline turn checks, plus the offline text check of the skill's message block; the scenario that publishes the issues (`skill-request-writes-issues`) is a single call that never sees an interview message and does not guard it. This changes no behaviour of the skill, the evaluations or the tests: only what the mapping and its Risks section say.

## Failure flows

- The installer cannot create the labels (no `gh`, `gh` not authenticated, no GitHub repository, GitHub refuses): the installation completes, and the installer prints one line saying the priority labels were not created and that `factory doctor` creates them.
- `factory doctor` cannot create a missing priority label: it warns with the label's name and the `gh label create` command to run; the other checks go on.
- `/factory-request` cannot add the priority label to the request: it says so in its report, with the label to add by hand, and goes on creating the use cases.
- The interview session cannot start or cannot go on with an owner answer (usage limit, missing CLI, the session cannot be resumed): the evaluation reports an infrastructure error, as for any agent that could not run (exit status 2 of `evals/run.sh`), not a failed scenario.
- The session reaches 12 owner answers without ending the interview: it stops and the checks run on the turns gathered; a long interview is not by itself a failure.

## Requirements

- **FR-REQPREP-001**: `/factory-request` asks the owner the priority of the request, with the options `must`, `should`, `could` and `wont` and a recommended level.
- **FR-REQPREP-002**: The request `/factory-request` creates carries exactly one priority label, the one the owner chose; the skill creates the label when it is missing and does not change an existing one.
- **FR-REQPREP-003**: The use cases `/factory-request` creates carry no priority label.
- **FR-REQPREP-004**: Each message of the `/factory-request` interview asks exactly one question, with its options and recommended answer, and the skill waits for the answer before asking the next one. Every message that asks the owner something, the closing confirmation of the shared understanding included, is one ❓ question with its ➡️ recommendation; a message that asks nothing carries no ➡️.
- **FR-REQPREP-005**: The skill's use case template has a `**Documentation**` section right before `**Depends on**`, listing the user documentation the change updates and what each must say, or `none` with the reason, and the changelog entry.
- **FR-REQPREP-006**: Every use case `/factory-request` writes has a Documentation section.
- **FR-REQPREP-007**: The skill does not mention the factory label (`ai-dev`, `FACTORY_LABEL`) or tell the owner to label an issue to start the factory; it says the supervisor's queue launches the use cases, and that one is launched by hand by dispatching the factory workflow with its number or with `factory run <n>`.
- **FR-REQPREP-008**: `factory doctor`, with `gh` authenticated, creates every missing label among `priority:must`, `priority:should`, `priority:could` and `priority:wont`, reports each one, and leaves existing ones unchanged; when it cannot create one, it warns with the command to create it.
- **FR-REQPREP-009**: The installer creates every missing priority label of the four, leaving existing ones unchanged, when `gh` is authenticated for the project's GitHub repository; otherwise the installation completes and prints one line saying the labels were not created and that `factory doctor` creates them.
- **FR-REQPREP-010**: `factory tickets` adds no priority label to the use cases it creates.
- **FR-REQPREP-011**: The evaluation of the `factory-request` skill checks that the request carries exactly one priority label, that no use case carries one, and that every use case has a Documentation section before its Depends on section.
- **FR-REQPREP-012**: `docs/OPERATING.md` and `README.md`, where they describe preparing a request, say that `/factory-request` asks the request's priority and labels the request with it, and that `factory doctor` and the installer create the four priority labels; `docs/OPERATING.md` no longer mentions `priority:high` or `priority:low`. `CHANGELOG.md` has an entry for the change.
- **FR-REQPREP-013**: An evaluation scenario covering `skill:factory-request` runs one `/factory-request` session over several interview turns: the owner's first message is a need that leaves three functional decisions open and states no priority; after each turn a scripted owner answers `yes` in the same session; the session ends at the first turn without a ❓ question or after 12 owner answers.
- **FR-REQPREP-014**: That scenario passes only when, reading every assistant message of every turn: each question turn holds exactly one ❓ and exactly one ➡️; a turn without ❓ holds no ➡️; there are at least three question turns; and one question turn asks the priority question (names `must`, `should`, `could` and `wont`). A failure names the turn and the reason.
- **FR-REQPREP-015**: The scenario's results keep the session's transcript turn by turn, every assistant message and every owner answer in order; a session that cannot start or be resumed is reported as an infrastructure error, not a failure.
- **FR-REQPREP-016**: The offline tests run the turn checks of FR-REQPREP-014 against recorded transcripts: a conforming transcript passes; a transcript with two questions in one message, two questions in two messages of one turn, a question without a recommendation, no priority question, or fewer than three question turns each fails with its reason.
- **FR-REQPREP-017**: `evals/README.md` describes how a scenario plays a session of several turns with scripted owner answers.
- **FR-REQPREP-018**: In `docs/specifications/request-preparation/technical.md`, the test-case table maps TC-006 (FR-REQPREP-004) to the interview scenario `evals/scenarios/skill-request-interview/`, with its turn checks in `tests/interview.test.sh` and its offline text check in `tests/static.test.sh`, and no longer to `evals/scenarios/skill-request-writes-issues/`; the Risks section names the interview scenario as the guard of the one-question rule. The rows of the other test cases (TC-004, TC-009, TC-019) are unchanged.

## Acceptance criteria

- A session where the owner answers `should` to the priority question → the request is created with `priority:should`; its use cases have no priority label.
- A need with three open decisions → three messages, one question each, each with a recommendation; the second is asked only after the first is answered.
- The interview reaches the end of its decisions → the skill summarises them and asks `❓ **Shared understanding**: …` with a ➡️ recommending confirmation; no message of the session holds a ➡️ without a ❓.
- Reading `skills/factory-request/SKILL.md` → it states the closing-confirmation rule (the confirmation is a ❓ with its ➡️; no ➡️ without its ❓), and this specification lists that paragraph as the one skill text #154 adds.
- Every use case created by the skill has a Documentation section right before Depends on, either listing documentation updates or `none` with a reason, and naming the changelog entry.
- The skill's text contains no `ai-dev`, no `FACTORY_LABEL`, and says to launch a use case by dispatch or `factory run <n>`.
- Install the factory in a new project with `gh` authenticated → the four priority labels exist on its repository.
- A project with `priority:must` already present in another colour → `factory doctor` creates the three others and leaves `priority:must` as it was.
- `factory tickets` on a request labelled `priority:could` → the use cases it creates have no priority label.
- The interview evaluation with the current skill → a session of at least three question turns, each with one ❓ and one ➡️, one of them the priority question; the scenario passes and its results hold the transcript.
- The skill changed to ask its questions in rounds (two ❓ in one turn) → the interview evaluation fails, naming the turn with two questions.
- A recorded transcript where one turn has two assistant messages, each with one ❓ → the offline check fails, naming that turn.
- A recorded transcript with three question turns, none naming the four priority levels → the offline check fails: no priority question.
- Reading the test-case table of `technical.md` → TC-006 appears in a row naming `evals/scenarios/skill-request-interview/`, `tests/interview.test.sh` and `tests/static.test.sh`, and not in the row of `skill-request-writes-issues`; the Risks line on two questions in one message names the interview scenario.
