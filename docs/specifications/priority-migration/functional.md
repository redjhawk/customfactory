# Migrating a project to request priorities on `factory update`

## Purpose

Since #90, #91 and #92 the supervisor launches only the use cases of a request with a MoSCoW priority, every piece of the factory's own work belongs to a request, and the `ai-dev` label means nothing. A project that updates from an earlier version still has requests without a priority (their use cases are no longer launched), requests labelled `priority:high`/`priority:low`, issues labelled `ai-dev`, and factory work (`type:technical`, `base-bug`) outside any open request. The update migrates these once, so the queue keeps working without the owner relabelling by hand, and tells the owner what it decided. Use case 5 of #89 (issue #94).

## Actors

- **Owner**: runs `factory update` (or merges the update pull request the `factory-update` workflow opens), reads the update notice, changes any priority they disagree with, turns loose issues into requests.
- **Factory update**: `factory update`, by hand or from the `factory-update` workflow.
- **Ranking agent**: the agent that proposes a priority, with a one-line reason, for each request that has none.

## Definitions

- **Request**, **owner request**, **AI request**, **base bug**, **the request of an issue**, **belongs to no open request**: as in `ai-requests` (FR-AIREQ).
- **MoSCoW label**: `priority:must`, `priority:should`, `priority:could` or `priority:wont`. **Old priority label**: `priority:high` or `priority:low`.
- **Migration release**: the first release of the factory that contains this change.
- **Priority migration**: the GitHub changes of this specification, made by the update that installs the migration release (or a later one) on a project whose installed version is older than the migration release.
- **Loose issue**: an open issue that belongs to no open request, is not itself a request, and is neither a `type:technical` nor a `base-bug` issue, nor an issue labelled `factory-update`.
- **Update notice**: what `factory update` prints, and the Markdown summary it writes with `--summary` (the update pull request's description and the body of the `Agent factory vX.Y.Z is available` issue).

## Scope

- Priority labels of open owner requests.
- Removal of the `ai-dev` label from issues and pull requests.
- AI requests opened for open `type:technical` and `base-bug` issues that belong to no open request.
- The migration's section of the update notice, `--dry-run`, and its failure flows.
- `core/docs/UPDATING.md` and `CHANGELOG.md`.

## Exclusions

- Priority labels of AI requests: never added, removed or changed by the migration (FR-AIREQ-009, ADR 0006).
- Old priority labels on issues that are not owner requests (use cases, technical tasks, loose issues): left as they are; the supervisor already ignores them (FR-QUEUEPRIO-005).
- The repository's label definitions: `ai-dev`, `priority:high` and `priority:low` are not deleted from the repository; the labels are only removed from issues (and, for `ai-dev`, from pull requests, FR-PRIOMIG-007).
- A factory label of another name configured with the former `FACTORY_LABEL`: not removed (it already means nothing, FR-LAUNCH-012).
- Loose issues are listed, never converted, relabelled or commented on.
- Pull requests: only the `ai-dev` label is removed (FR-PRIOMIG-007); nothing else on a pull request changes.
- Updates from a version that already is the migration release or later: no priority migration.
- Running the ranking agent in the `factory-update` workflow (installing `claude` or giving it a token there): not done (#157); the documentation says what to do instead (FR-PRIOMIG-019, FR-PRIOMIG-020).

## Behaviour

### When the migration runs

- The priority migration runs during `factory update` when the installed version is older than the migration release and the version installed is the migration release or later. It runs once per such update, after the installer, and only on the update's repository on GitHub.
- An update from the migration release or later makes no change on GitHub and the notice has no migration section.
- Running the same update again (for example the `factory-update` workflow refreshing its pull request the next day, while the older version is still installed on the base branch) migrates again: issues already migrated are not changed again, and are listed again as their state now is (a request labelled by the first run is listed as kept).

### Priorities of owner requests

For each open owner request:

- **It has exactly one MoSCoW label**: it keeps it. Any old priority label on it is removed.
- **It has two or more MoSCoW labels**: its labels are not changed, except that any old priority label is removed; it is listed as having conflicting priority labels, for the owner to fix.
- **It has no MoSCoW label and only `priority:high`**: it gets `priority:must`, and `priority:high` is removed.
- **It has no MoSCoW label and only `priority:low`**: it gets `priority:could`, and `priority:low` is removed.
- **It has no MoSCoW label and either no old priority label or both of them**: the ranking agent proposes `must`, `should` or `could` for it, with a one-line reason; the request gets that label and its old priority labels are removed. The ranking agent never proposes `wont`.
- Closed requests are never changed.

### The `ai-dev` label

- The `ai-dev` label is removed from every issue and every pull request that carries it, open or closed (merged included).
- Removing it changes nothing else on the issue or pull request: its stage label, its other labels, its state and its run stay as they were.
- When the pull requests cannot be read, the issues are still handled, and the `ai-dev` list says `pull requests failed: they could not be read` with the reason. A pull request whose label cannot be removed is listed as failed with its number, like an issue.

### AI requests for factory work outside a request

- Each open issue labelled `type:technical` or `base-bug` that belongs to no open request becomes the work of a new AI request, as in FR-AIREQ: the AI request is labelled `type:ai-request` and one priority label, `priority:must` when the issue is labelled `base-bug`, `priority:could` otherwise; its title is the issue's title; the issue becomes its sub-issue, and gets `type:technical` when it did not carry it.
- The AI request's body says that the factory opened it when migrating to request priorities, names its work issue and, when the issue had one, its former parent issue, the priority given with its rule (base bug: `must`; other work: `could`), and that the owner may change the priority label.
- An issue that already is the work of an open request (directly or through parent issues) is not changed. No issue gets more than one AI request, including when the migration runs again.
- A later run recognises the AI request an earlier run opened for an issue from what the AI request's body says when it is opened (that the migration opened it, for that issue), even when the earlier run could neither add `Work: #<n>` to its body nor link the issue as its sub-issue. The issue is then listed as already held by that AI request (`ai-request #140 (could) already holds #76`), no AI request is opened for it, and neither issue is changed. An AI request opened for #76 is never taken as the AI request of #7 or #760. A closed AI request is not recognised.
- The factory creates the labels `type:ai-request` and the four MoSCoW labels when they are missing, and leaves existing labels as they are.

### Issues already in the factory

- An issue in the factory, or whose run is queued or running, when the update or its merge happens is not stopped, restarted, launched again or resumed because of the migration. Its run goes on from its stage, under the version that runs it.

### The update notice

The notice, in the printed output and the `--summary` file, has a section `## Migration to request priorities` with these lists, each line naming the issue by number:

- **Request priorities**: one line per open owner request, with the priority it has after the migration and a one-line reason:
  - `#10 must: was priority:high` (and `could: was priority:low`);
  - `#11 should: <the ranking agent's reason>`, marked as proposed by the ranking agent;
  - `#12 could: kept, already labelled`;
  - `#13 conflicting priority labels: label it with one priority`;
  - `#14 no priority: <why>` when the migration could not give it one (failure flows).
- **AI requests opened**: one line per AI request opened, with its number, its priority and its work, for example `ai-request #140 (could) holds #76`.
- **Loose issues**: one line per loose issue with its number and title, and one sentence asking the owner to turn each into a request or the use case of one, since the supervisor ranks loose issues after every request's work.
- **The `ai-dev` label**: one combined count of the issues and pull requests it was removed from, `ai-dev was removed from 5 issues and pull requests` (with `--dry-run`: `ai-dev would be removed from 5 issues and pull requests`), or, when none carried it, `No issue or pull request carried ai-dev.`; then any failure lines.
- An empty list says `none`.
- The section ends with what the owner should review: the priorities proposed by the ranking agent, the AI requests opened, and the loose issues.

### `--dry-run`

- `factory update --dry-run` changes nothing on GitHub (no label added or removed, no issue opened or linked) and does not run the ranking agent.
- It prints the migration section as it would be, except that a request the ranking agent would label is listed as `#11 priority to be proposed by the ranking agent`, and an AI request to be opened is listed as `ai-request (could) for #76` without a number.

## Failure flows

- **GitHub cannot be read** (no `gh`, not authenticated, no GitHub repository, network): the update of the files completes as today; no change is made on GitHub; the migration section says that the migration did not run, why, and points to `core/docs/UPDATING.md`, which says how to do it by hand.
- **The ranking agent cannot run or fails**: requests it should have labelled keep their labels and are listed `no priority: the ranking agent failed; label it by hand`; the rest of the migration goes on.
- **One change on GitHub is refused** (a label, an AI request, a sub-issue link): it is listed in the migration section with the issue it concerns and that it failed; the other changes go on, and the update completes.
- **An AI request is opened but its work cannot be linked as its sub-issue**: listed as failed; the AI request's body still names its work.
- A migration failure never makes `factory update` exit with an error, and never stops the update pull request from being opened.

### The ranking agent in the `factory-update` workflow (#157)

The `factory-update` workflow has no ranking agent (it installs neither `claude` nor its credentials). When the migration runs there, every open owner request that needs the ranking agent is listed `no priority` and keeps no MoSCoW label: this is the expected result of that path, not a fault. The documentation tells the owner so, and gives the two ways out:

- run `factory update` locally, with `claude` installed and signed in, while the installed version on the base branch is still older than the migration release (that is, before merging the update pull request); the ranking agent then proposes the priorities;
- or label each request listed `no priority` by hand with one MoSCoW label, which is the only way once the update pull request is merged (the migration does not run again, ADR 0007).

## Requirements

- **FR-PRIOMIG-001**: `factory update` makes the priority migration only when the installed version is older than the migration release and the version it installs is the migration release or later; an update from the migration release or later makes no change on GitHub and its notice has no migration section.
- **FR-PRIOMIG-002**: An open owner request with exactly one MoSCoW label keeps it; any `priority:high` or `priority:low` on it is removed.
- **FR-PRIOMIG-003**: An open owner request with two or more MoSCoW labels keeps them, loses any old priority label, and is listed `conflicting priority labels`.
- **FR-PRIOMIG-004**: An open owner request with no MoSCoW label and only `priority:high` gets `priority:must`; with only `priority:low`, `priority:could`; the old label is removed.
- **FR-PRIOMIG-005**: An open owner request with no MoSCoW label and no old priority label, or both, gets the priority `must`, `should` or `could` the ranking agent proposes, and loses its old priority labels; the notice lists it with that priority, the agent's one-line reason, and that the agent proposed it.
- **FR-PRIOMIG-006**: The migration adds, removes or changes no priority label on an AI request, a closed issue, or an issue that is not an owner request, except the priority label of an AI request it opens.
- **FR-PRIOMIG-007**: The `ai-dev` label is removed from every open or closed issue and every open, closed or merged pull request that carries it, and nothing else on those issues and pull requests changes.
- **FR-PRIOMIG-008**: Each open `type:technical` or `base-bug` issue that belongs to no open request becomes the `type:technical` sub-issue of one new AI request labelled `type:ai-request` and `priority:must` (base bug) or `priority:could` (other work), titled as its work, whose body says the migration opened it, its work, its work's former parent if any, the priority with its rule, and that the owner may change it.
- **FR-PRIOMIG-009**: An issue that belongs to an open request is not given an AI request, and running the migration again opens no second AI request and changes no issue it already migrated.
- **FR-PRIOMIG-010**: The migration creates `type:ai-request` and the four MoSCoW labels when missing and leaves existing labels unchanged.
- **FR-PRIOMIG-011**: An issue in the factory, or with a queued or running run, when the update runs or is merged is not stopped, restarted, launched again or resumed because of the migration, and keeps its stage label.
- **FR-PRIOMIG-012**: The update notice, printed and in the `--summary` file, has a `## Migration to request priorities` section listing each open owner request with its priority and a one-line reason, each AI request opened with its priority and work, each loose issue with its title and the request to turn it into a request, and the number of issues and pull requests `ai-dev` was removed from; an empty list says `none`; the section ends with what the owner should review.
- **FR-PRIOMIG-013**: Loose issues are listed and not changed: no label, comment, parent or AI request.
- **FR-PRIOMIG-014**: `factory update --dry-run` makes no change on GitHub, does not run the ranking agent, and prints the migration section with the planned changes, a request the agent would label shown as `priority to be proposed by the ranking agent`.
- **FR-PRIOMIG-015**: When GitHub cannot be read, the update completes with no change on GitHub and the migration section says that the migration did not run, why, and to follow `core/docs/UPDATING.md`.
- **FR-PRIOMIG-016**: When the ranking agent fails, the requests it should have labelled stay without a MoSCoW label and are listed `no priority` with the reason; the rest of the migration is done.
- **FR-PRIOMIG-017**: A refused change on GitHub is listed as failed with its issue, the other changes are made, and `factory update` exits as it would without the migration.
- **FR-PRIOMIG-018**: `core/docs/UPDATING.md` says what the update to the migration release changes on GitHub (priorities given, old priority labels replaced, `ai-dev` removed, AI requests opened, loose issues listed), what the owner should review afterwards, and how to do the migration by hand when it did not run; `CHANGELOG.md` has an entry for the change, with upgrade notes saying the same in short.
- **FR-PRIOMIG-019**: The section "From 1.1 to 1.2" of `core/docs/UPDATING.md` says that the `factory-update` workflow cannot run the ranking agent, so that, when the migration runs there, every open owner request that needs the ranking agent is listed `no priority` and stays without a MoSCoW label, and that this is expected; it advises either running `factory update` locally with `claude` signed in before the update pull request is merged, or labelling by hand each request listed `no priority`, and says that after the merge only labelling by hand remains. It no longer suggests that the workflow gives these requests a priority.
- **FR-PRIOMIG-020**: `CHANGELOG.md` has a new release entry whose upgrade notes say, in short, the same as FR-PRIOMIG-019: in the `factory-update` workflow the ranking agent does not run and requests without a priority are listed `no priority`; run `factory update` locally with `claude` signed in before merging the update, or label those requests by hand. The 1.2.0 entry is not rewritten.
- **FR-PRIOMIG-021**: An open AI request that a run of the migration opened for an issue is recognised by a later run as that issue's AI request from the body it was opened with, even when that run's edit naming the work in its body (`Work: #<n>`) and its sub-issue link both failed: the later run opens no AI request for the issue, changes neither issue, and lists `ai-request #<AI request> (<priority>) already holds #<n>`. An AI request opened for one issue is never recognised as the AI request of another issue whose number shares digits with it (for #76: not #7, not #760). This is #158's requirement: the technical sections and test cases of this recognition trace to FR-PRIOMIG-021 and FR-PRIOMIG-009, never to FR-PRIOMIG-019.
- **FR-PRIOMIG-022**: The `ai-dev` part of the notice gives one combined count of issues and pull requests: `ai-dev was removed from <N> issues and pull requests` (with `--dry-run`: `ai-dev would be removed from <N> issues and pull requests`), or `No issue or pull request carried ai-dev.` when none carried it. It never calls pull requests issues. When the pull requests cannot be read, it lists `pull requests failed: they could not be read` with the reason, and the `ai-dev` label is still removed from the issues; an issue or pull request whose label cannot be removed is listed as failed with its number.
- **FR-PRIOMIG-023**: `core/docs/UPDATING.md` says that the migration removes `ai-dev` from issues and pull requests, and its steps for doing the migration by hand remove `ai-dev` from both open and closed issues and open, closed and merged pull requests.
- **FR-PRIOMIG-024**: The migration deletes no label definition from the repository: after it, `ai-dev`, `priority:high` and `priority:low` are still defined. It removes `priority:high` and `priority:low` only from issues (FR-PRIOMIG-002 to FR-PRIOMIG-005), and `ai-dev` from issues and pull requests (FR-PRIOMIG-007).

## Acceptance criteria

- Open requests #10 (`priority:high`) and #11 (no priority label), updating from 1.1.0 → #10 is labelled `priority:must` without `priority:high`, listed `#10 must: was priority:high`; #11 gets the ranking agent's priority, listed with the agent's reason.
- Open request #12 `priority:could` and `priority:low` → #12 keeps `priority:could`, loses `priority:low`, listed as kept.
- Open follow-up #76 (`type:technical`) of the closed loose bug #67 → a new AI request labelled `type:ai-request` and `priority:could` holds #76 as its sub-issue; its body names #76 and #67; the notice lists it.
- Open `base-bug` #133 under no request → a new AI request labelled `priority:must` holds it.
- Open technical task #80 of a use case of open request #89 → unchanged, no AI request.
- Open loose issue #30 → unchanged, listed with its title under the loose issues.
- Issue #42 at `factory:implement` with `ai-dev` → `ai-dev` is removed, `factory:implement` stays, its run goes on.
- Issues #42 and #43 (closed) and pull requests #44 (merged) and #45 (open) carry `ai-dev` → it is removed from all four, nothing else on them changes, and the notice says `ai-dev was removed from 4 issues and pull requests`.
- No issue or pull request carries `ai-dev` → the notice says `No issue or pull request carried ai-dev.`
- The pull requests cannot be read, issue #42 carries `ai-dev` → `ai-dev` is removed from #42, the notice says `ai-dev was removed from 1 issues and pull requests` and lists `pull requests failed: they could not be read` with the reason.
- AI request #131 with no priority label (the owner removed it) → still none after the migration.
- The same update run a second time → no label changed, no AI request opened; #10 and #11 are listed as kept.
- A first run opens AI request #140 for #76, but adding `Work: #76` to its body and linking #76 as its sub-issue both fail; the same update run again → no second AI request, #140 and #76 unchanged, listed `ai-request #140 (could) already holds #76`; open `type:technical` #7, outside any request, still gets its own AI request.
- An update from the migration release to a later one → no change on GitHub, no migration section.
- `factory update --dry-run` → nothing changes on GitHub, no agent runs, and the section lists `#11 priority to be proposed by the ranking agent`.
- The ranking agent fails → #11 stays without a priority, listed `no priority: the ranking agent failed; label it by hand`; #10 is still migrated.
- An owner reads "From 1.1 to 1.2" in `core/docs/UPDATING.md` → it says the `factory-update` workflow cannot run the ranking agent, that requests without a priority are then listed `no priority`, and to run `factory update` locally with `claude` signed in before merging, or to label them by hand.
- An owner reads the newest release's upgrade notes in `CHANGELOG.md` → they say the same in short.

## Traceability (#176)

No behaviour changes. The recognition of an earlier AI request from its body (#158) is FR-PRIOMIG-021, together with FR-PRIOMIG-009; FR-PRIOMIG-019 is only the `core/docs/UPDATING.md` note of #157. Every reference to #158's work in this subject's documents (technical IDs, test cases) names FR-PRIOMIG-021 and FR-PRIOMIG-009, never FR-PRIOMIG-019.

## Label-definitions exclusion (#184)

No behaviour changes. The exclusion of the repository's label definitions now agrees with FR-PRIOMIG-007, and FR-PRIOMIG-024 states it as a requirement: the migration deletes no label definition, removes `priority:high` and `priority:low` only from issues, and removes `ai-dev` from issues and pull requests. No code or test changes are asked for.
