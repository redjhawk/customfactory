# No failing tests for #184

The whole change is an edit of the specification documents, already made by the specification stage in commit 481cf68 (`docs(spec): functional specification for #184`), in `docs/specifications/priority-migration/functional.md`:

- the Exclusions bullet starting `The repository's label definitions:` now says the labels are only removed from issues "(and, for `ai-dev`, from pull requests, FR-PRIOMIG-007)";
- the new requirement FR-PRIOMIG-024 says the same thing.

The issue asks for no change to code or behaviour. So no test can fail before an implementation, because there is nothing left to implement.

These tests stay as regression checks, and all of them pass:

- `tests/priority-migration-label-definitions.test.sh` (new, added to `tests/run.sh`): TC-001 to TC-003 check the wording. Each check is also tried on planted copies, and refuses the old wording, a bullet missing a label name, a duplicated or renumbered ID, and a contradictory "ai-dev only from issues" line. TC-006 runs `priority-migration-docs.test.sh` and `priority-migration-traceability.test.sh`.
- `tests/priority-migration.test.sh`, section "#184": TC-004 and TC-005 run the real migration against the fake `gh`. They check that no call deletes or edits a label definition (`gh label delete`, `gh label edit`, a REST DELETE or PATCH on `repos/…/labels/<name>`, a GraphQL `deleteLabel` or `updateLabel`) and that the three label definitions remain. The fake `gh` really removes or renames the definition in its state on those calls, and a planted-call check proves that both checks fail when a definition is deleted or renamed (review finding R1-01). This holds on a normal run, a rerun, a dry run, and when pull requests can't be read and a removal is refused. They also check that `priority:high` and `priority:low` are removed only from issues, a pull request keeps `priority:high`, and `ai-dev` is removed from issues and pull requests.
