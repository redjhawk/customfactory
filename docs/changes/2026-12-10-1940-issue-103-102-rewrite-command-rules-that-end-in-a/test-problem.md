# Test problem (developer stage, #103)

The implementation is complete and `tests/folder-rules.test.sh` passes 50/50. TC-012 (`tests/install.test.sh`), TC-025 and TC-026 pass. gates, e2e, tickets, components, placeholders, setup and supervisor pass too. Four checks still fail, and this stage cannot fix them.

## 1. TC-022, TC-023, TC-024 (`tests/static.test.sh`) check files outside the code stages' paths

The code stages may edit only `core/** skills/** templates/** tools/** tests/** evals/** examples/** install.sh CHANGELOG.md README.md`. `docs/` is not on that list, and the edit to `docs/MONOREPOS.md` was refused. These checks depend on it:

- TC-022 and TC-023: `docs/MONOREPOS.md` line 31 still shows `"Bash(bash tools/tests/:*)"`; it must show `"Bash(bash tools/tests/*)"`. `examples/monorepo/config.sh` is fixed.
- TC-024: `docs/CONFIGURATION.md` must show `Bash(<prefix>/*)` and say that `Bash(<prefix>/:*)` matches nothing under the folder.

No implementation can make these pass. Either a stage that may write `docs/` (the spec stage) makes these two edits, or `docs/MONOREPOS.md` and `docs/CONFIGURATION.md` are added to the code paths for this change. Text proposed for `docs/CONFIGURATION.md`, after the "Commands are Claude Code `Bash` rules" bullet (line 14):

> - **A folder of scripts**: grant `Bash(<prefix>/*)`, for example `Bash(bash tests/*)` for `bash tests/install.test.sh`. A rule `Bash(<prefix>/:*)` matches no command under the folder: Claude Code refuses every script in it. `factory update` rewrites such folder command rules, and `factory doctor` warns about them.

## 2. log-groups TC-012 (`tests/log-groups.test.sh:373`) conflicts with TC-026

`tests/log-groups.test.sh` (#90's test, not in `tests.lock`) requires the topmost section of `CHANGELOG.md` to mention "stage" and "group" together. That section was 0.9.0. TC-026 (and the project's release rule) requires this change to add a new topmost section, 0.10.0, about folder command rules. Both can't pass unless the new section mentions log groups, which this change doesn't touch.

Fix in the tests stage: make log-groups TC-012 read the `## 0.9.0` section instead of the topmost one, for example `awk '/^## 0\.9\.0 /{on=1; next} /^## /{on=0} on' CHANGELOG.md`. The neighbouring check at line 372 can then check that section exists.
