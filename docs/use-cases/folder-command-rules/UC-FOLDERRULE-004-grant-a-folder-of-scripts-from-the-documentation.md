# UC-FOLDERRULE-004: Grant a folder of scripts by following the documentation

**Covers:** FR-FOLDERRULE-012, FR-FOLDERRULE-013, FR-FOLDERRULE-014, FR-FOLDERRULE-015

## Actor

Owner.

## Preconditions

- The owner wants agents to run the scripts in a folder, for example `bash tests/install.test.sh`.

## Main flow

1. The owner opens `docs/CONFIGURATION.md`.
2. It tells the owner to write `Bash(<prefix>/*)` (for example `Bash(bash tests/*)`) and explains that `Bash(<prefix>/:*)` matches nothing under the folder.
3. The owner copies a rule from `docs/MONOREPOS.md` or `examples/monorepo/config.sh`; both show the working form `Bash(bash tools/tests/*)`.
4. The owner reads `core/docs/UPDATING.md`, which says an update rewrites folder command rules in `.factory/config.sh` and lists them in its notice.
5. The owner finds the change in `CHANGELOG.md`.

## Alternative and error flows

- **3a. The owner already has a rule in the old form:** `factory doctor` warns and `factory update` rewrites it (UC-FOLDERRULE-003, UC-FOLDERRULE-001).

## Postconditions

- The owner's rule grants the folder and agents can run its scripts.
- No documentation, example or template shows a folder command rule except to explain why it does not work.
