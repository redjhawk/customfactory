# A factory update accepts only a release tag as its ref: technical specification

Functional specification: [functional.md](functional.md). Issue #149 (part of #148). Change folder test cases: `TC-001`..`TC-022`.

## Tiers

- **Bash scripts (`core/bin`)**: affected. `core/bin/update.sh` validates `--ref` (see Design 1).
- **Workflow templates (`templates/github/workflows/factory-update.yml`)**: affected (Design 2 and 3).
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected; it does not run `factory update`.
- **Prompts, skills, evals, `install.sh`**: not affected. The installer's own `--ref` is out of scope; `update.sh` still passes it the validated tag.
- **This repository's `.github/workflows/factory-update.yml`**: not touched (the code stages cannot edit it, and it receives the fix through the update pull request of the release containing this change). Manual follow-up: none.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file, nothing hard to undo, no refactoring.
- **Documentation**: `core/docs/UPDATING.md`, `docs/SECURITY.md`, a changelog fragment.

## Design

### 1. `core/bin/update.sh`: one rule for the command line and the workflow

The workflow's Check and Update steps call `factory update`, so the rule lives only here.

- Right after the argument loop, before `cd`, the manifest, any network call or `mktemp`, add:
  - `--ref` with no following value (`$# -lt 2`) → `fail "--ref needs a value (a release tag vX.Y.Z)"`. (Today `$2` unset under `set -u` gives a cryptic error.) `fail` is defined before the loop is used or moved above it.
  - If `REF` is non-empty and does not match `^v[0-9]+\.[0-9]+\.[0-9]+$` (bash `[[ $REF =~ … ]]`, the regex in a variable, with explicit `[0-9]`, not `\d` or a locale class) → `fail "invalid ref '$REF': expected a release tag in the format vX.Y.Z (for example v0.8.2), or no --ref for the latest release"`. The value is printed with `%s` through `fail` (it already uses `printf '%s'`), never evaluated. Bash `$` in `=~` matches only at the end of the string, so a trailing newline is rejected; leading and trailing spaces, quotes and metacharacters fail the match.
  - `--ref ''` is `REF=""`: the latest release (FR-002, TC-007).
- After `REF=$(latest_tag)`, the resolved latest tag is held to the same rule (defence in depth: the API's answer is data from outside). A mismatch fails with the same message.
- Update the header usage comment: `--ref <tag>` is a release tag `vX.Y.Z`. The `-h` text (`sed -n '2,13p'`) keeps its line range; adjust it only if the header lines move.
- Order guarantees (FR-003): nothing is downloaded, no file changes, no `--summary` file is written, because validation precedes all of that. `--check` and the full update share the code path.
- `core/bin/factory` line 11 (usage): `[--ref <tag>]` becomes `[--ref vX.Y.Z]`.

### 2. Workflow: who runs it

Job `update` condition becomes
`if: vars.FACTORY_UPDATES != 'off' && (github.event_name == 'schedule' || github.actor == github.repository_owner)`.
The schedule is tested by event, not by actor: for a cron run `github.actor` is whoever last changed the schedule. The owner comparison is the one of `factory.yml`, `factory-repair.yml` and `factory-tickets.yml` (FR-005, TC-016). The `on:` block (cron `17 6 * * *`, `workflow_dispatch` with input `ref`, default empty) is unchanged. The `if:` uses `vars.` and `github.` in an expression, which is allowed: FR-006 concerns `run:` blocks only.

### 3. Workflow: inputs and variables as data

Every value that came from an input, a variable or a previous step's output reaches a `run:` block only through `env:`, which GitHub passes as environment, never as part of the script text.

- **Check step**: add `env: REF: ${{ inputs.ref }}`. Script:
  ```
  args=()
  [ -z "$REF" ] || args=(--ref "$REF")
  out=$(.factory/core/bin/factory update --check "${args[@]}")
  ```
  (with `${args[@]}` empty, `set -u`-safe on the runner's bash 5; the tests run it with bash 4: use `${args[@]+"${args[@]}"}`). The rest of the step is unchanged. On a rejected ref, `update.sh` exits 1 inside `$(…)`; the default `bash -e` stops the step before anything is written to `GITHUB_OUTPUT`, and the error text (on stderr, shown in the log) names the value (FR-004). The Update step does not run because `steps.check.outputs.state` is unset.
- **Update step**: its `env:` gains `FACTORY_GIT_NAME: ${{ vars.FACTORY_GIT_NAME }}`, `FACTORY_GIT_EMAIL: ${{ vars.FACTORY_GIT_EMAIL }}`, `FACTORY_UPDATES: ${{ vars.FACTORY_UPDATES }}`. Script changes:
  - `git config user.name "${FACTORY_GIT_NAME:-agent-factory}"`, `git config user.email "${FACTORY_GIT_EMAIL:-agent-factory@users.noreply.github.com}"` (unset and empty both give the default, as `||` did; TC-018).
  - `elif [ "$FACTORY_UPDATES" = auto ]; then` replaces the `${{ vars.FACTORY_UPDATES }}` test (TC-019).
  - `TAG` and `BASE` keep coming from `env:`; `TAG` is a validated tag (or empty only when the step is skipped).
- The env names are the contract between the file and the tests (`REF`, `FACTORY_GIT_NAME`, `FACTORY_GIT_EMAIL`, `FACTORY_UPDATES`, `TAG`, `BASE`, `RUNNER_TEMP`, `GITHUB_OUTPUT`).
- The Merge step already passes `PR`, `HOLD`, `ISSUE` through `env:`; its `if:` expression stays.
- The `with: ref: ${{ vars.FACTORY_BASE_BRANCH || 'main' }}` of checkout is not shell code; unchanged.
- Update the header comment of the workflow: manual runs are owner-only, `ref` is `vX.Y.Z` or empty, and inputs and variables reach scripts as data.

### 4. Offline check of the workflow (FR-007)

Implemented inside `tests/update-ref.test.sh` as a function `scan_run_blocks <file>`: a small node or awk pass over the YAML text that collects each `run:` value (inline `run: cmd` and block scalars `run: |` / `>` until the indentation falls back) and exits non-zero, printing the expression, when a block contains `${{ … }}` matching `inputs\.`, `github\.event\.inputs\.`, `vars\.`, `steps\.`, or `github\.` (spacing-tolerant: `${{inputs.ref}}`, multi-line expressions). It ignores `env:`, `if:`, `with:` values and comments. It fails when the file is missing or has no `run:` block. TC-010/011 run the function on mutated copies in a temp dir; TC-012 on the delivered file. A `run:` block whose whole text is empty counts as a block.

### Validation, errors, compatibility

- Accepted: `^v[0-9]+\.[0-9]+\.[0-9]+$` only; the rule appears once in `update.sh`. The workflow adds no second regex, so there is no drift between the terminal and the workflow (decision rule 3).
- Error message contains the received value verbatim, the literal `vX.Y.Z`, prefix `factory update:`, exit 1.
- Compatibility: every ref the daily run and the documentation use today is `vX.Y.Z`; the only newly rejected values are non-release refs (branch names, SHAs, pre-release tags), which is the intent. Projects installed before this change still carry the old workflow until their update pull request merges; they keep the old behaviour until then (the new `update.sh` shipped by the release protects the terminal and, once present, the old workflow's Check step too, since the old step passes the ref to it; the injection in the old YAML itself is only closed by the new file).
- Concurrency: none.

## Files to change

| File | Change |
|---|---|
| `core/bin/update.sh` | validate `--ref` and the resolved latest tag; usage comment |
| `core/bin/factory` | usage line 11 |
| `templates/github/workflows/factory-update.yml` | owner-only `if:`; `env:` for `REF`, `FACTORY_GIT_NAME`, `FACTORY_GIT_EMAIL`, `FACTORY_UPDATES`; scripts as above; header comment |
| `core/docs/UPDATING.md` | FR-009: owner-only manual run; `ref` / `--ref` is `vX.Y.Z` or empty |
| `docs/SECURITY.md` | FR-009: inputs and variables as data; owner-only manual runs of `factory-update` |
| `changelog.d/149.md` | `Step: patch`, section `### Changes` with the sentence of FR-009 (check with `tools/release.sh check`) |
| `tests/update-ref.test.sh` | new: all `TC-` of this change |

The `FACTORY_UPDATES` header comment and `README.md` need no change. Existing greps in `tests/install.test.sh` (lines 171-176: `grep -q '^#### Upgrade notes'`, `gh issue create --title "$title" --label factory-update`, `if: vars.FACTORY_UPDATES == 'auto'`) stay valid because those lines are kept verbatim.

## Test files per case

All in `tests/update-ref.test.sh` (picked up by `tests/run.sh`), built on the helpers of `tests/install.test.sh` for the fake release source (a local git repository and a release directory used through `--repo file://…`; a stub `curl` and `gh` on `PATH` that log every call give the request log).

| Cases | Part of the file |
|---|---|
| TC-001..TC-008 | command-line section: real `core/bin/factory` in a project copy |
| TC-009..TC-012 | static section: `scan_run_blocks` on the delivered and mutated workflow files |
| TC-013..TC-015, TC-017..TC-019 | step section: extract each `run:` block from the YAML text (the test's own extractor), run it with `bash -e`, env set as the step's `env:` lists, stub `gh`, `git` remote and `factory` |
| TC-016 | `if:` of job `update` read from the file; evaluated by a small evaluator in the test over the contexts listed, compared with the condition of `factory.yml` |
| TC-020..TC-022 | text checks of `core/docs/UPDATING.md`, `docs/SECURITY.md` and `changelog.d/*.md`; `tools/release.sh check` on the fragment |

## Technical IDs

| ID | Description | Covers |
|---|---|---|
| TS-UPDATEREF-001 | `update.sh` rejects any non-empty `--ref` not matching `^v[0-9]+\.[0-9]+\.[0-9]+$` before any other work; message has the value and `vX.Y.Z` | FR-UPDATEREF-001, 003 |
| TS-UPDATEREF-002 | empty or absent `--ref` resolves the latest release; the resolved tag is validated too | FR-UPDATEREF-002 |
| TS-UPDATEREF-003 | Check step takes `REF` from `env:` and builds its arguments as an array; a failing `update.sh` stops the step before `GITHUB_OUTPUT` | FR-UPDATEREF-004 |
| TS-UPDATEREF-004 | job `if:` runs the schedule and the repository owner only | FR-UPDATEREF-005 |
| TS-UPDATEREF-005 | Update step takes name, email and updates mode from `env:` with `${VAR:-default}`; no `${{ }}` of input, variable or step output in any `run:` | FR-UPDATEREF-006, 008 |
| TS-UPDATEREF-006 | `scan_run_blocks` offline check | FR-UPDATEREF-007 |
| TS-UPDATEREF-007 | documentation and changelog fragment | FR-UPDATEREF-009 |

## Risks

- Bash 4 and an empty array under `set -u`: use the `${args[@]+"${args[@]}"}` form (tested by TC-014).
- The YAML scan is text-based; it must be conservative (flag any `${{` of the listed contexts in a `run:` scalar), so false positives in `run:` are possible and acceptable, false negatives are not.
