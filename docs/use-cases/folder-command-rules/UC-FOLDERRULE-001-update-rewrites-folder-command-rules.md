# UC-FOLDERRULE-001: `factory update` rewrites folder command rules

**Covers:** FR-FOLDERRULE-001, FR-FOLDERRULE-002, FR-FOLDERRULE-003, FR-FOLDERRULE-004, FR-FOLDERRULE-005, FR-FOLDERRULE-006, FR-FOLDERRULE-007

## Actor

Owner (running `factory update`), or the factory-update workflow (running `factory update --summary`).

## Preconditions

- The project has the factory installed, on any earlier version.
- `.factory/config.sh` holds at least one folder command rule, for example `"Bash(bash tests/:*)"` in `FACTORY_CODE_COMMANDS`, in `FACTORY_VERIFY_COMMANDS`, or in a component function.

## Main flow

1. The actor runs `factory update` (the workflow adds `--summary`).
2. The factory installs the new version.
3. The factory rewrites every folder command rule in `.factory/config.sh` into its working form (`Bash(bash tests/:*)` → `Bash(bash tests/*)`), in every command list, including component functions, multi-line arrays and commented-out lines.
4. Everything else in the file stays byte for byte the same; `Bash(npm test:*)`, `Bash(bash -n:*)` and rules already in the working form are not changed.
5. The update notice lists each rewritten rule on its own line as `<before> → <after>`, in the printed output and, with `--summary`, in the pull request description.
6. The owner reviews the notice (or the update pull request) and sees what changed.

## Alternative and error flows

- **3a. No folder command rule, or no `.factory/config.sh`:** the file is left as it is (or absent) and the notice says nothing about command rules.
- **1a. The actor runs `factory update` again:** `.factory/config.sh` does not change and no rewrite is listed.
- **1b. The installed version predates this change:** the update still rewrites the rules in that one run; the project does not update twice.

## Postconditions

- `.factory/config.sh` holds no folder command rule and differs from before only in the rewritten rules.
- The owner knows each rule that changed.
