# Releasing the agent factory

For maintainers of this repository. Projects install and update from releases (see [UPDATING.md](../core/docs/UPDATING.md)), so a release is a promise: what it ships was tested, its checksum is published, and its notes say what a project must do.

## Automatic releases (this repository runs its own factory)

This repository has the factory installed (`.factory/`), so issues launched by the supervisor's queue, a dispatch of the factory workflow or `factory run <n>` are built by it, and every change it merges is a release:

1. **The implement agent chooses the step** (`.factory/local/prompts/implement.md`): it raises `core/VERSION` by one patch, minor or major step from the compatibility rules below, and writes the changelog entry. The spec reviewer checks that the step is not too small (`.factory/local/prompts/review-spec.md`), and the `green` gate (`.factory/local/gates.sh`) checks it is exactly one step above `main` with a matching entry.
2. **`auto-release.yml`** runs when a merge into `main` changes `core/VERSION`: the offline tests, then the evaluations: for a patch release only the scenarios covering what changed since the previous release (every scenario when the engine, `core/bin/`, changed), for a minor or major release every scenario, 3 runs each. A scenario below its bar runs 5 more times, and those runs decide: 3 runs cannot tell an agent that is right 90 % of the time from one at 60 %. Only if all pass does it push the tag `vX.Y.Z` (with `FACTORY_TOKEN`, so that `release.yml` starts), and step 5 below publishes the release.
3. **When evaluations fail** (or an agent hit a usage limit), nothing is released and the run fails: fix the cause through a new issue, whose own version step supersedes the unreleased one, or re-run `auto-release` from the Actions tab once the limit resets.

The manual steps below still work for a release made by hand.

## Steps

1. **Evaluate.** Run the behavioural evaluations on `main`, several times each: `evals/run.sh --runs 3 --jobs 6`. Every scenario at its bar. (Pull requests ran the scenarios they concern; a release runs all of them on the combination.)
2. **Write the changelog entry** at the top of `CHANGELOG.md`:
   ```markdown
   ## 0.3.0 — 2026-12-05

   ### Upgrade notes

   - What a project must or may do: a new setting worth setting, a token permission, a file to merge by hand.

   ### Changes

   - …
   ```
   Leave out *Upgrade notes* when there is nothing to do. `factory update` shows every section between the installed and the new version, and the update pull request quotes them.
3. **Bump `core/VERSION`** to the same number, in the same pull request as the changelog. Merge it once CI is green.
4. **Tag and push** the merge commit:
   ```sh
   git switch main && git pull
   git tag -a v0.3.0 -m "v0.3.0" && git push origin v0.3.0
   ```
5. **The `release` workflow** checks that the tag, `core/VERSION` and the changelog agree, runs the offline tests, and publishes the GitHub release with `agent-factory-v0.3.0.tar.gz` (a `git archive` of the tag), `SHA256SUMS`, and the changelog entry as notes. Check the release page once it is done.

Projects see it the next day through their `factory-update` workflow (merged by itself where `FACTORY_UPDATES=auto`), or at once with `factory update --check`.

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
