# Test cases: a factory update accepts only a release tag as its ref (#149)

Planned files: `tests/update-ref.test.sh` (command line, workflow file, documentation), run by `tests/run.sh`. All cases are offline. "Fake release source" means the local fixture the existing update tests use in place of GitHub (a local git repository with tags `v0.8.2`, `v1.2.3`, `v12.0.10`); a download is detected by a request log of that fixture that stays empty. "Sentinel" is a file path in a temporary directory that the injected command would create.

## Command line

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-UPDATEREF-001, UC-UPDATEREF-001 | integration (real `factory` script, fake release source) | Given a project installed at `v0.8.1` and releases up to `v0.8.2`. When `factory update --check --ref v0.8.2`. Then exit 0 and the last output line is `available v0.8.2`. | Same with `--ref v12.0.10` (multi-digit groups, release exists) → exit 0, last line names `v12.0.10`. |
| TC-002 | FR-UPDATEREF-001, UC-UPDATEREF-001 | integration | Given the same project at `v0.8.2`. When `factory update --check --ref v0.8.2`. Then exit 0 and the last line starts with `current`. | Tag accepted but already installed. |
| TC-003 | FR-UPDATEREF-002, UC-UPDATEREF-001 | integration | Given releases up to `v1.2.3` and the project at `v0.8.2`. When `factory update --check` with no `--ref`. Then exit 0 and the last line is `available v1.2.3`. | Also `factory update --ref v0.8.2` (no `--check`) updates the files to the `v0.8.2` content of the fixture and exits 0. |
| TC-004 | FR-UPDATEREF-003, UC-UPDATEREF-002 | integration | Given the project. When `factory update --check --ref <v>` for each of `v1.2`, `1.2.3`, `v1.2.3-rc1`, `v1.2.3 ` (trailing space), ` v1.2.3` (leading space), `v1.2.3.4`, `V1.2.3`, `v1.2.x`, `v1..3`, `v1.2.3\n` (trailing newline). Then each exits non-zero; stderr contains the value received and the literal `vX.Y.Z`; the fake release source's request log is empty; `git status --porcelain` of the project is empty. | Table-driven; each value is a separate run. |
| TC-005 | FR-UPDATEREF-003, UC-UPDATEREF-002 | integration | Given the project and a sentinel path in a temp dir. When `factory update --check --ref` is given each of `v1.2.3; touch <sentinel>`, `$(touch <sentinel>)`, `` `touch <sentinel>` ``, `v1.2.3' && touch <sentinel> '`, `v1.2.3\|touch <sentinel>`. Then each exits non-zero, stderr contains the value and `vX.Y.Z`, and the sentinel does not exist. | Shell metacharacters; the value is quoted when the test passes it, so only the script could execute it. |
| TC-006 | FR-UPDATEREF-003, UC-UPDATEREF-002 | integration | Same values as TC-004 and TC-005, with `factory update --ref <v>` (no `--check`) and `--summary <file>`. Then non-zero exit, the format message, no file of the project changed, the installed-version record unchanged, no summary file written, request log empty. | Both subcommand forms apply the same rule. |
| TC-007 | FR-UPDATEREF-003 | integration | When `factory update --check --ref ''` (explicit empty value). Then it behaves as no `--ref`: same output as TC-003. | Empty is not an error. |
| TC-008 | FR-UPDATEREF-003, FR-UPDATEREF-001 | integration | When `--ref` is given as the last argument with no value, or the rejected value comes before other options (`--ref bad --summary f`). Then non-zero exit, no download, no change. | Argument order; missing value. |

## Workflow file (`templates/github/workflows/factory-update.yml`)

The workflow cases run the real `run:` blocks extracted from the file with `bash`, with the step's `env:` values supplied as environment variables, a real `factory` script, the fake release source and stub `gh` and `git` on `PATH` that log their arguments.

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-009 | FR-UPDATEREF-006, UC-UPDATEREF-004, UC-UPDATEREF-005 | unit (static check of the file) | Given the delivered workflow. When every `run:` block is scanned for `${{ … }}`. Then none contains an expression that reads `inputs.`, `github.event.inputs.`, or `vars.`; the Check step reads the ref and the Update step the name, email and updates mode from `env:` entries. | Also no `${{ steps.*.outputs.* }}` or `github.*` expression in a `run:` block. |
| TC-010 | FR-UPDATEREF-007, UC-UPDATEREF-005 | integration | Given copies of the workflow with a `run:` line changed to contain, in turn, `${{ inputs.ref }}`, `${{ github.event.inputs.ref }}`, `${{ vars.FACTORY_UPDATES }}`, `${{ vars.FACTORY_GIT_NAME \|\| 'x' }}`, `${{ inputs.ref && format('--ref {0}', inputs.ref) \|\| '' }}`. When the offline check runs on each copy. Then it fails each time and its output names the expression. | Expression spanning a multi-line `run: \|` block; an expression with different spacing (`${{inputs.ref}}`). |
| TC-011 | FR-UPDATEREF-007, UC-UPDATEREF-005 | integration | Given a copy where the same expressions appear only in `env:`, `if:` and `with:` values, and in comments. When the check runs. Then it passes. | The check flags only `run:` blocks. |
| TC-012 | FR-UPDATEREF-007, UC-UPDATEREF-005 | integration | When the check runs on the delivered `templates/github/workflows/factory-update.yml`. Then it passes. | The test fails if the file is missing or has no `run:` block (no vacuous pass). |
| TC-013 | FR-UPDATEREF-004, FR-UPDATEREF-003, UC-UPDATEREF-003 | integration | Given the Check step run with env `REF=bad tag`. When it runs. Then exit non-zero, output contains `bad tag` and `vX.Y.Z`, nothing is written to `GITHUB_OUTPUT`. Then the Update step does not run (its `if` needs `state == 'available'`, which is not set), so the stub `gh` log has no `pr create`, `issue create` or `push`. | Also `REF='v1.2.3; touch <sentinel>'`, `$(touch <sentinel>)` and `` `touch <sentinel>` ``: sentinel absent. |
| TC-014 | FR-UPDATEREF-002, UC-UPDATEREF-003 | integration | Given the Check step with env `REF` empty and a fake release source at `v1.2.3` with the project at `v0.8.2`. When it runs. Then exit 0 and `GITHUB_OUTPUT` holds `state=available` and `tag=v1.2.3`. | Same with the schedule (no `REF` variable set at all): same output. |
| TC-015 | FR-UPDATEREF-002, FR-UPDATEREF-001, UC-UPDATEREF-003 | integration | Given the Check step with `REF=v0.8.2`, releases up to `v1.2.3`. When it runs. Then `GITHUB_OUTPUT` holds `tag=v0.8.2` (not the latest). | Chosen release older than the latest. |
| TC-016 | FR-UPDATEREF-005, UC-UPDATEREF-003 | unit (static check of the file) | Given the delivered workflow parsed as YAML. When the `if:` of job `update` is read and evaluated for the contexts below with a small evaluator written in the test (or by matching the condition's exact text). Then: event `schedule` → runs; `workflow_dispatch` by `github.repository_owner` → runs; `workflow_dispatch` by another actor → skipped; any event with `FACTORY_UPDATES` = `off` → skipped. | Owner comparison uses the actor and `github.repository_owner` like the other factory workflows (the test reads their condition to compare, not to copy). `trigger` of `workflow_dispatch` remains declared with input `ref` and default empty; the cron schedule is unchanged (`17 6 * * *`). |
| TC-017 | FR-UPDATEREF-008, FR-UPDATEREF-006, UC-UPDATEREF-004 | integration | Given the Update step run with env `FACTORY_GIT_NAME=O'Brien "x"`, `FACTORY_GIT_EMAIL=ob@example.com`, `TAG=v1.2.3`, in a real temporary git repository (stub `gh`, stub `factory` that changes one file, push to a local bare remote). When it runs. Then `git log -1 --format='%an'` is exactly `O'Brien "x"` and `%ae` is `ob@example.com`. | Name with `$(touch <sentinel>)` and `` `touch <sentinel>` ``, and a name with a trailing space and a backslash: stored verbatim, sentinel absent. |
| TC-018 | FR-UPDATEREF-008, UC-UPDATEREF-004 | integration | Given the Update step with `FACTORY_GIT_NAME` and `FACTORY_GIT_EMAIL` unset or empty. When it runs. Then the author is `agent-factory <agent-factory@users.noreply.github.com>`. | Defaults kept for unset and for empty. |
| TC-019 | FR-UPDATEREF-006, UC-UPDATEREF-004 | integration | Given two runs of the Update step with different values of the name, email and `FACTORY_UPDATES` (`pr` and `auto`, plus a hostile value). When the scripts the shell executes are compared (the `run:` text taken from the file is byte-identical, and the `bash -x` command words that are not the variables' values are the same). Then the script text does not depend on the variables, and with `FACTORY_UPDATES=auto` the issue text contains "merged as soon as its checks pass", with `pr` it contains "Review the pull request". | The `auto`/`pr` branch still selects the right notice; a hostile `FACTORY_UPDATES` (`x"; touch <sentinel>; "`) selects the `pr` text and creates no sentinel. |

## Documentation

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-020 | FR-UPDATEREF-009, UC-UPDATEREF-006 | unit (text check) | When `core/docs/UPDATING.md` is read. Then it contains a statement that only the repository owner can launch `factory-update` by hand, and that `ref` and `factory update --ref` must be a release tag `vX.Y.Z` or empty for the latest release. | Matches on the key words (`owner`, `vX.Y.Z`, `--ref`, `empty`) within one paragraph, not an exact sentence. |
| TC-021 | FR-UPDATEREF-009, UC-UPDATEREF-006 | unit (text check) | When `docs/SECURITY.md` is read. Then it says that workflow inputs and repository variables are passed to scripts as data, never as shell code, and that manual runs of `factory-update` are owner-only. | Same key-word approach. |
| TC-022 | FR-UPDATEREF-009, UC-UPDATEREF-006 | unit (text check) | When `changelog.d/` is listed. Then one fragment contains the text "`factory update --ref` and the factory-update workflow accept only a release tag `vX.Y.Z` (or nothing for the latest release); the workflow passes its input and variables as data and runs by hand only for the repository owner." and the fragment follows the format `tests/release.test.sh` and `docs/RELEASING.md` require. | Existing release test still passes with the fragment. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-UPDATEREF-001 | TC-001, TC-002, TC-008, TC-015 |
| FR-UPDATEREF-002 | TC-003, TC-014, TC-015 |
| FR-UPDATEREF-003 | TC-004, TC-005, TC-006, TC-007, TC-008, TC-013 |
| FR-UPDATEREF-004 | TC-013 |
| FR-UPDATEREF-005 | TC-016 |
| FR-UPDATEREF-006 | TC-009, TC-017, TC-019 |
| FR-UPDATEREF-007 | TC-010, TC-011, TC-012 |
| FR-UPDATEREF-008 | TC-017, TC-018 |
| FR-UPDATEREF-009 | TC-020, TC-021, TC-022 |

| Use case | Cases |
|---|---|
| UC-UPDATEREF-001 | TC-001, TC-002, TC-003 |
| UC-UPDATEREF-002 | TC-004, TC-005, TC-006 |
| UC-UPDATEREF-003 | TC-013, TC-014, TC-015, TC-016 |
| UC-UPDATEREF-004 | TC-009, TC-017, TC-018, TC-019 |
| UC-UPDATEREF-005 | TC-009, TC-010, TC-011, TC-012 |
| UC-UPDATEREF-006 | TC-020, TC-021, TC-022 |

Flows: the terminal flow (TC-003 to TC-006), the workflow flow (TC-013 to TC-016) and the variables flow (TC-017 to TC-019) each have integration cases that run the real script or step. A real run on GitHub Actions (owner versus another actor, `bad tag` input) is checked in the verification stage on the running system, not offline.
