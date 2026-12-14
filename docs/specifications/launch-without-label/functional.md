# Factory runs launched only by the queue, by dispatch or locally

## Purpose

Today the factory label (`ai-dev`, `FACTORY_LABEL`) both starts a factory run when it is added to an issue and marks the issue as in the factory. A run costs 5-15 USD, and anyone with triage rights, or the factory itself, starts one by adding a label. Nothing may start the factory by accident: the supervisor's queue launches issues, and the owner launches one on purpose by dispatch or locally. Use case 3 of #89 (issue #92).

## Actors

- **Owner**: dispatches the factory workflow with an issue number, runs `factory run <n>` locally, answers a stopped issue with a comment, configures the project.
- **Supervisor**: launches the next candidate of its queue and resumes stopped issues (FR-QUEUEPRIO, FR-AIREQ).
- **Factory**: runs a change, opens base bugs and split sub-issues; `factory tickets` opens the use cases of a request.

## Definitions

- **Stage label**: a label `factory:<stage>` the factory puts on an issue it runs (for example `factory:spec`, `factory:needs-input`, `factory:split`). The owner's labels `factory:small` and `factory:tickets` (or the names configured for them) are not stage labels.
- **Issue in the factory**: an open issue with a stage label and without `factory-hold`.
- **Launch**: the start of the first factory run on an issue.

## Scope

- What starts a factory run: dispatch of the factory workflow, `factory run <n>`, the supervisor's queue, and the resumptions of today.
- How the factory and the supervisor tell that an issue is in the factory.
- The removal of `FACTORY_LABEL` from the configuration, the installed workflows, the messages of the factory and the documentation.

## Exclusions

- Relabelling or converting existing projects and issues that carry `ai-dev` (the migration use case of #89).
- The `factory:tickets` label, which starts `factory tickets` on a request (not a factory run): unchanged.
- Which issues the queue launches and in which order: FR-QUEUEPRIO and FR-AIREQ, unchanged except that base bugs and split sub-issues now wait for the queue.
- The work branch name `ai-dev/issue-<n>`: unchanged.

## Behaviour

### What starts a run

- Adding or removing any label on an issue never starts a factory run, whatever the label (`ai-dev`, a stage label, a priority label or any other).
- The owner launches one issue on purpose by dispatching the factory workflow with its number, or with `factory run <n>` on their machine. The run starts on that issue and it gets `factory:spec` (or the stage it resumes at), as today.
- The supervisor launches the next candidate of its queue by dispatching the factory workflow with the candidate's number. It posts its launch comment on the issue as today; it adds no label to start the run.
- A project with the supervisor off launches only by dispatch or locally.
- An issue the supervisor has launched is not launched again while its run is waiting to start or running, as today.

### Resuming

- An owner comment on an issue in the factory resumes its run as today (for example an answer to `factory:needs-input`). An owner comment on an issue that is not in the factory starts nothing.
- The supervisor's resumptions work as today: after a usage limit, a retried stop, a repair, a closed issue it waited for, or an owner comment that started no run. It looks for them among the issues in the factory.

### Issues the factory opens

- A base bug is opened with `base-bug` and `type:technical`, as the work of its AI request (FR-AIREQ-003), and no label that starts or marks a run. The supervisor launches it ahead of every other candidate (FR-AIREQ-011), or the owner dispatches it. The change that found it waits for it to be closed, as today.
- A split sub-issue is opened as a sub-issue of the issue it splits, with no label that starts or marks a run. The supervisor launches it from its queue, or the owner dispatches it. The comment the factory posts on the split issue says that its sub-issues are launched by the supervisor's queue or by dispatch.
- `factory tickets` labels nothing to start a run; its comment on the request says that the use cases are launched by the supervisor's queue, or one by one by dispatch or `factory run <n>`.

### The `ai-dev` label and `FACTORY_LABEL`

- `ai-dev` has no meaning for the factory: an issue that carries it is treated as if it did not. It neither starts a run, nor counts as in the factory, nor keeps an issue out of the queue.
- `FACTORY_LABEL` is no longer read; a value left in a project's configuration or repository variables changes nothing.
- The configuration templates and the installed workflows no longer mention `FACTORY_LABEL`.
- `factory doctor` no longer checks that the factory label exists.
- The pull requests the factory opens keep the title `ai-dev #<n>: <title>`, whatever `FACTORY_LABEL` was set to.

## Failure flows

- The supervisor cannot dispatch the factory workflow (GitHub refuses, network): the issue is not launched, the supervisor's summary says that the launch of #N failed, and the issue remains a candidate at the next pass.
- A dispatched run fails before it sets a stage label: the issue is not in the factory; the supervisor launches it again at a later pass only as a candidate of its queue, after the wait it gives a launched issue today.

## Requirements

- **FR-LAUNCH-001**: Adding or removing a label on an issue never starts a factory run.
- **FR-LAUNCH-002**: Dispatching the factory workflow with an issue number starts a run on that issue, which gets `factory:spec` (or the stage it resumes at); `factory run <n>` does the same locally.
- **FR-LAUNCH-003**: The supervisor launches a candidate by dispatching the factory workflow with its number, posts its launch comment, and adds no label to the issue to start the run.
- **FR-LAUNCH-004**: With the supervisor off, no issue is launched except by dispatch or `factory run <n>`.
- **FR-LAUNCH-005**: An issue is in the factory when it is open, has a stage label and has no `factory-hold`; `factory:small` and `factory:tickets` are not stage labels. The supervisor reads which issues are in the factory, and which are in development, from this rule only.
- **FR-LAUNCH-006**: An owner comment on an issue in the factory resumes its run as today; an owner comment on an issue that is not in the factory starts no run.
- **FR-LAUNCH-007**: The supervisor's resumptions (usage limit, retried stop, repair, closed issue waited for, owner comment that started no run) work as today on the issues in the factory.
- **FR-LAUNCH-008**: A base bug is opened without any label that starts or marks a run, and is launched by the supervisor's queue (first, FR-AIREQ-011) or by dispatch; the change that found it waits for it as today.
- **FR-LAUNCH-009**: A split sub-issue is opened without any label that starts or marks a run, and is launched by the supervisor's queue or by dispatch; the split comment says so.
- **FR-LAUNCH-010**: `factory tickets` adds no label that starts a run, and its comment on the request says that the use cases are launched by the supervisor's queue, or by dispatch or `factory run <n>`, never by adding a label.
- **FR-LAUNCH-011**: An issue carrying `ai-dev` is treated as if it did not: the label neither starts a run, nor makes the issue in the factory, nor excludes it from the queue.
- **FR-LAUNCH-012**: `FACTORY_LABEL` is not read by the factory, the supervisor, `factory doctor` or the installed workflows, and appears in no configuration template; `factory doctor` does not check for the factory label.
- **FR-LAUNCH-013**: The factory's pull request titles stay `ai-dev #<n>: <title>`.
- **FR-LAUNCH-014**: An issue the supervisor launched is not launched again while its run is waiting to start or running; a failed dispatch is reported in the summary and leaves the issue a candidate at the next pass.
- **FR-LAUNCH-015**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GITHUB.md`, `docs/CONFIGURATION.md`, `README.md` and `templates/agents-block.md` (the factory block of `AGENTS.md`) describe launching by the supervisor's queue, by dispatch or by `factory run <n>`, and resuming by an owner comment on an issue in the factory; none of them, nor `core/`, `skills/` or `templates/`, tells the owner to add a factory label or mentions `FACTORY_LABEL`. `CHANGELOG.md` has an entry for the change.

## Acceptance criteria

- The owner adds `ai-dev` to an issue → no run starts.
- The owner adds `priority:must` to a request and nothing else → no run starts until the supervisor's next pass launches its next use case.
- The owner dispatches the factory workflow with issue 42 → a run starts on #42, which gets `factory:spec`.
- #42 stopped at `factory:needs-input`; the owner answers in a comment → the run resumes as today.
- The owner comments on an issue with no stage label → no run starts.
- A supervisor pass with a ready use case of a `priority:must` request → the use case is launched by dispatch, with the supervisor's launch comment and no `ai-dev` label.
- The tests fail on the base branch during the run of #140 → the base bug is opened without `ai-dev`; the next supervisor pass launches it first in the queue; #140 waits for it.
- An issue with `ai-dev` and no stage label, of a request in focus with `priority:should` → it is a candidate like any other use case.
- A project whose configuration still sets `FACTORY_LABEL=foo` → labelling an issue `foo` starts nothing; `factory doctor` says nothing about it.
