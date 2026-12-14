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

## Scope

- The `/factory-request` skill (`skills/factory-request/SKILL.md`): the priority question, the priority label of the request, one question per message, the Documentation section of the use case template, how its use cases are launched.
- Creation of the four priority labels by the installer and by `factory doctor`.
- `factory tickets`: no priority label on the use cases it creates.
- The skill's evaluation, `docs/OPERATING.md` and `README.md` where they describe preparing a request, and `CHANGELOG.md`.

## Exclusions

- Labelling requests that already exist (the migration use case of #89).
- The priority of AI requests (FR-AIREQ) and how the supervisor reads priorities (FR-QUEUEPRIO): unchanged.
- The use cases that `factory tickets` writes keep their current sections; only the skill's use case template gets the Documentation section.
- The installed copies of the skill under `.agents/skills/` and `.claude/skills/` are refreshed by installing or updating the factory, not edited by hand.

## Behaviour

### The priority of the request

- During the interview, `/factory-request` asks the owner the priority of the request as one of its questions: the options `must`, `should`, `could` and `wont`, with its recommended level and why.
- When it creates the request, it adds the one priority label the owner chose (`priority:should` when the owner answered `should`). It creates that label first when it is missing, and leaves an existing label as it is.
- The use cases it creates carry no priority label.
- The final issues it shows before creating them state the request's priority.

### One question per message

- Each message of the interview asks exactly one question, with the options the skill sees and its recommended answer, worded so that "yes" accepts the recommendation.
- The skill waits for the owner's answer before asking the next question. A need with three open decisions gives three messages, one question each.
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

## Failure flows

- The installer cannot create the labels (no `gh`, `gh` not authenticated, no GitHub repository, GitHub refuses): the installation completes, and the installer prints one line saying the priority labels were not created and that `factory doctor` creates them.
- `factory doctor` cannot create a missing priority label: it warns with the label's name and the `gh label create` command to run; the other checks go on.
- `/factory-request` cannot add the priority label to the request: it says so in its report, with the label to add by hand, and goes on creating the use cases.

## Requirements

- **FR-REQPREP-001**: `/factory-request` asks the owner the priority of the request, with the options `must`, `should`, `could` and `wont` and a recommended level.
- **FR-REQPREP-002**: The request `/factory-request` creates carries exactly one priority label, the one the owner chose; the skill creates the label when it is missing and does not change an existing one.
- **FR-REQPREP-003**: The use cases `/factory-request` creates carry no priority label.
- **FR-REQPREP-004**: Each message of the `/factory-request` interview asks exactly one question, with its options and recommended answer, and the skill waits for the answer before asking the next one.
- **FR-REQPREP-005**: The skill's use case template has a `**Documentation**` section right before `**Depends on**`, listing the user documentation the change updates and what each must say, or `none` with the reason, and the changelog entry.
- **FR-REQPREP-006**: Every use case `/factory-request` writes has a Documentation section.
- **FR-REQPREP-007**: The skill does not mention the factory label (`ai-dev`, `FACTORY_LABEL`) or tell the owner to label an issue to start the factory; it says the supervisor's queue launches the use cases, and that one is launched by hand by dispatching the factory workflow with its number or with `factory run <n>`.
- **FR-REQPREP-008**: `factory doctor`, with `gh` authenticated, creates every missing label among `priority:must`, `priority:should`, `priority:could` and `priority:wont`, reports each one, and leaves existing ones unchanged; when it cannot create one, it warns with the command to create it.
- **FR-REQPREP-009**: The installer creates every missing priority label of the four, leaving existing ones unchanged, when `gh` is authenticated for the project's GitHub repository; otherwise the installation completes and prints one line saying the labels were not created and that `factory doctor` creates them.
- **FR-REQPREP-010**: `factory tickets` adds no priority label to the use cases it creates.
- **FR-REQPREP-011**: The evaluation of the `factory-request` skill checks that the request carries exactly one priority label, that no use case carries one, and that every use case has a Documentation section before its Depends on section.
- **FR-REQPREP-012**: `docs/OPERATING.md` and `README.md`, where they describe preparing a request, say that `/factory-request` asks the request's priority and labels the request with it, and that `factory doctor` and the installer create the four priority labels; `docs/OPERATING.md` no longer mentions `priority:high` or `priority:low`. `CHANGELOG.md` has an entry for the change.

## Acceptance criteria

- A session where the owner answers `should` to the priority question → the request is created with `priority:should`; its use cases have no priority label.
- A need with three open decisions → three messages, one question each, each with a recommendation; the second is asked only after the first is answered.
- Every use case created by the skill has a Documentation section right before Depends on, either listing documentation updates or `none` with a reason, and naming the changelog entry.
- The skill's text contains no `ai-dev`, no `FACTORY_LABEL`, and says to launch a use case by dispatch or `factory run <n>`.
- Install the factory in a new project with `gh` authenticated → the four priority labels exist on its repository.
- A project with `priority:must` already present in another colour → `factory doctor` creates the three others and leaves `priority:must` as it was.
- `factory tickets` on a request labelled `priority:could` → the use cases it creates have no priority label.
