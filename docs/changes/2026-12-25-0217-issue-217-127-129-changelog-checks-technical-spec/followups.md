# Follow-ups of #217

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Changelog-checks specs: say release v1.5.0 consumed changelog.d/129.md

Issue: https://github.com/redjhawk/customfactory/issues/235

**Problem:** `docs/specifications/changelog-checks/functional.md:73` says `changelog.d/129.md` exists, and `technical.md:51` and the #217 table (`technical.md:92`) say `bash tools/release.sh check changelog.d/129.md` passes / is run. Release v1.5.0 consumed the fragment into the `## 1.5.0` section of `CHANGELOG.md`, so the file is gone and the command fails.

**Suggested work:** word the acceptance criterion like TC-001: '`changelog.d/129.md` holds the entry until the daily release turns it into a `CHANGELOG.md` section (1.5.0); the change itself adds no `CHANGELOG.md` section and does not modify `core/VERSION`.' In `technical.md`, add one sentence that v1.5.0 consumed the fragment and that the `release.sh check` runs only while the fragment exists. Keep `1.3.2` out of `technical.md` (TC-004 of #217).

**If left as is:** A reader or agent who follows the acceptance criterion (or the technical spec's present-tense `tools/release.sh check changelog.d/129.md`) recreates changelog.d/129.md, and the next daily release writes the #129 entry a second time into CHANGELOG.md.

## R1-03 Name the TC-029 SIGPIPE fix of `tests/merge-update-docs.test.sh:100` (`grep -qxF` → `grep

Name the TC-029 SIGPIPE fix of `tests/merge-update-docs.test.sh:100` (`grep -qxF` → `grep -xF >/dev/null` under pipefail) in the PR description of #234 or in the release notes, and check the other tests for the same `… | grep -q` pattern after a producer that writes a lot (`grep -rn 'grep -q' tests/`).

## R1-04 Drop the tautological `n` loop and `[ "$n" -le 1 ]` check of TC-003 (#217) in `tests/chang

Drop the tautological `n` loop and `[ "$n" -le 1 ]` check of TC-003 (#217) in `tests/changelog-checks.test.sh:445-447`, and the matching corner case of TC-003 in the #217 testcases.md.

## R1-05 In `tests/changelog-checks.test.sh` (#217 block, about lines 420-490), check the RELEASING

In `tests/changelog-checks.test.sh` (#217 block, about lines 420-490), check the RELEASING.md 'never touches' sentence only in TC-003 and the `Step: patch` line only in TC-001.

## R1-06 TC-002 (#217) in `tests/changelog-checks.test.sh:430-436` depends on the local `main`; con

TC-002 (#217) in `tests/changelog-checks.test.sh:430-436` depends on the local `main`; consider printing a visible skip marker the suite counts, or leaving the CHANGELOG.md/core/VERSION diff check to the pipeline's gate.

## R1-07 In TC-007 (#217), `tests/changelog-checks.test.sh:482-487`, capture the loop output with `

In TC-007 (#217), `tests/changelog-checks.test.sh:482-487`, capture the loop output with `$(...)` instead of writing `$WORK/tc007-217.txt` and reading it back, and build the message without the double sed substitution.

## R1-08 TC-006/TC-007 (#217) in `tests/changelog-checks.test.sh:460-490` match free prose; if the

TC-006/TC-007 (#217) in `tests/changelog-checks.test.sh:460-490` match free prose; if the specification is reworded, prefer structural assertions (named fragment, absent `1.3.2`, no Files to change row for `CHANGELOG.md`/`core/VERSION`) over word lists.
