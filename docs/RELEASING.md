# Releasing the agent factory

For maintainers of this repository. Projects install and update from releases (see [UPDATING.md](../core/docs/UPDATING.md)), so a release is a promise: what it ships was tested, its checksum is published, and its notes say what a project must do.

## Automatic releases (this repository runs its own factory)

This repository has the factory installed (`.factory/`), so issues launched by the supervisor's queue, a dispatch of the factory workflow or `factory run <n>` are built by it. It releases **once a day**, gathering every change merged since the previous release:

1. **Each change leaves a changelog fragment**, `changelog.d/<issue>.md` (format in [changelog.d/README.md](../changelog.d/README.md)): its step (`Step: patch`, `minor` or `major`, chosen by the implement agent from the compatibility rules below, `.factory/local/prompts/implement.md`) and its `### Upgrade notes`, `### Optional notes` and `### Changes` (see [Upgrade notes and optional notes](#upgrade-notes-and-optional-notes)). It never touches `core/VERSION` or `CHANGELOG.md`, so changes developed in parallel do not conflict over them. The spec reviewer checks that the step is not too small (`.factory/local/prompts/review-spec.md`), and the `green` gate (`.factory/local/gates.sh`) checks the fragment with `tools/release.sh check` and refuses a change to `core/VERSION` or `CHANGELOG.md`. A change made by hand that projects see leaves a fragment too, named after its issue or branch; one that only touches this repository's own process (its workflows, `.factory/local/`, maintainer documents) needs none.
2. **`auto-release.yml`** runs every day at 03:23 UTC (and from the Actions tab). With no fragment it does nothing. Otherwise `tools/release.sh next` gives the version: `core/VERSION` raised by the largest step of the pending fragments. It runs the offline tests, then the evaluations on `main`: for a patch release only the scenarios covering what changed since the previous release (every scenario when the engine, `core/bin/`, changed), for a minor or major release every scenario, 3 runs each. A scenario below its bar runs 5 more times, and those runs decide. When they pass, `tools/release.sh apply` writes one `CHANGELOG.md` entry (all the upgrade notes, then all the optional notes, then all the changes, in issue order), sets `core/VERSION` and removes the fragments; the workflow commits that to `main` as `release: vX.Y.Z` and pushes the tag, which starts `release.yml` (step 5 below).
3. **When evaluations fail** (or an agent hit a usage limit), nothing is released and nothing changes: the fragments wait for the next day's run, or re-run `auto-release` from the Actions tab once the cause is fixed or the limit resets. A failure of the change itself is fixed through a new issue, whose fragment joins the pending ones.

To list what the next release will contain: `ls changelog.d/`; `tools/release.sh next` prints its version.

The manual steps below still work for a release made by hand; `tools/release.sh apply X.Y.Z YYYY-MM-DD` writes steps 2 and 3 from the pending fragments.

## Steps

1. **Evaluate.** Run the behavioural evaluations on `main`, several times each: `evals/run.sh --runs 3 --jobs 6`. Every scenario at its bar. (Pull requests ran the scenarios they concern; a release runs all of them on the combination.)
2. **Write the changelog entry** at the top of `CHANGELOG.md`:
   ```markdown
   ## 0.3.0 — 2026-12-05

   ### Upgrade notes

   - What a project must do: a token permission, a renamed setting to change.

   ### Optional notes

   - What a project may do or should know: a new setting worth setting.

   ### Changes

   - …
   ```
   Leave out *Upgrade notes* when there is nothing to do, and *Optional notes* when there is nothing to say. `factory update` shows every section between the installed and the new version, and the update pull request quotes them.
3. **Bump `core/VERSION`** to the same number, in the same pull request as the changelog. Merge it once CI is green.
4. **Tag and push** the merge commit:
   ```sh
   git switch main && git pull
   git tag -a v0.3.0 -m "v0.3.0" && git push origin v0.3.0
   ```
5. **The `release` workflow** checks that the tag, `core/VERSION` and the changelog agree, runs the offline tests, and publishes the GitHub release with `agent-factory-v0.3.0.tar.gz` (a `git archive` of the tag), `SHA256SUMS`, and the changelog entry as notes. Check the release page once it is done.

Projects see it the next day through their `factory-update` workflow (merged by itself where `FACTORY_UPDATES=auto`), or at once with `factory update --check`.

## Upgrade notes and optional notes

A fragment, and a release entry, has two separate kinds of notes; both sections are optional.

- *Upgrade notes* are what a project must do: an action of its owner without which the release does not work as before (a token permission to grant, a renamed setting to change).
- *Optional notes* are what a project may do or should know: a new setting worth trying, a behaviour worth knowing.

To choose, ask whether the release works as before without the action: when it does, write an optional note. Only upgrade notes hold an automatic update (`FACTORY_UPDATES=auto`), for every version between the installed and the new one; optional notes appear in the update pull request and its notice under their own heading. Files to merge by hand and failing checks hold an update as before. The notes of releases already published keep their meaning: each of their *Upgrade notes* sections still holds.

A change that the update itself makes in a project is not something its owner must do. Example: the update replaces a workflow file the project did not edit, so that is no upgrade note; at most an optional note says what the new workflow does.

## Compatibility rules

A change to the factory must keep projects and their changes in flight working, within a major version:

- **Stages**: a stage is never renamed or removed in a minor version. `factory.sh` stops on an unknown stage, so a rename in a major version needs a mapping from the old name.
- **`state.json`**: new fields are optional (read with a default); existing fields keep their meaning.
- **Settings**: a renamed setting keeps working under its old name until the next major version, with a warning in `factory doctor`. A new setting has a default that keeps the previous behaviour, and appears in `templates/config.example.sh`; `tests/static.test.sh` fails when the code reads a setting that no document mentions, and `tests/gates.test.sh` loads a minimal `config.sh` under `set -euo pipefail` to catch a setting without a default.
- **Files the installer manages**: a file that moves is a removal plus an addition, which projects that edited the old one see as a conflict; say so in the upgrade notes.
- **Prompts and skills**: each change runs its evaluation scenarios (ADR 0004).

The end-to-end test resumes a change in the format 0.1.0 left; when a release changes what is on a work branch, add a case like it for the previous version.

## Versions

[Semantic versioning](https://semver.org): patch for fixes, minor for features that are off or compatible by default, major for anything a project must act on. Before 1.0.0, a minor version may need an action too; its upgrade notes say which.
