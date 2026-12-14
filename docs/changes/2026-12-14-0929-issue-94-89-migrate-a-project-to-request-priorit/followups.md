# Follow-ups of #94

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Settle whether the priority migration removes ai-dev from pull requests

Issue: https://github.com/redjhawk/customfactory/issues/156

**Problem:** `docs/specifications/priority-migration/functional.md:37` says 'Pull requests: never changed', and FR-PRIOMIG-007 speaks only of issues. `core/bin/priority-migration.sh:189-191`, technical.md step 6, TC-006 and `core/docs/UPDATING.md:205` remove ai-dev from pull requests too, and the notice counts them as issues (`priority-migration.sh:210`).

**Suggested work:** ask the owner. Then either amend the exclusion and FR-PRIOMIG-007 to include pull requests and change the notice to say 'issues and pull requests', or drop the `gh pr list` part along with TC-006's #44 expectation and the doc wording.

**If left as is:** The functional spec contradicts the shipped behaviour and its own test cases, and the notice counts pull requests as issues. A later change or review checked against FR-PRIOMIG-007 and the exclusion will flag or revert the PR removal.

## R1-02 Priority migration: the ranking agent cannot run in the factory-update workflow

Issue: https://github.com/redjhawk/customfactory/issues/157

**Problem:** `core/bin/priority-migration.sh:110` runs `claude`, but `templates/github/workflows/factory-update.yml` installs neither claude nor its token. In the workflow path every request without a priority ends up `no priority`.

**Suggested work:** say in `core/docs/UPDATING.md` (section 'From 1.1 to 1.2') and in the CHANGELOG upgrade notes that the workflow cannot run the ranking agent. Advise running `factory update` locally with `claude` signed in, or labelling the requests listed `no priority` by hand. Optionally, add a claude install step and the token to the update workflow template for later migrations.

**If left as is:** In projects updated by the factory-update workflow (the default path), every open request without a priority stays unlabelled, and its use cases are not launched until the owner labels it by hand. The documentation does not warn that this is the expected result in the workflow.

## R1-03 Priority migration: recognise an earlier AI request without relying on later edits

Issue: https://github.com/redjhawk/customfactory/issues/158

**Problem:** `core/bin/priority-migration.sh:137-142,163-171`. Idempotency depends on the 'Work: #<n>' body edit or the sub-issue link succeeding after creation.

**Suggested work:** make `holder()` also match an open `type:ai-request` whose body contains the migration's 'for #<n>' text, which `open_ai_request` always writes. Or include 'Work: #<n>' in the body at creation.

**If left as is:** When both the body edit and the sub-issue link of a new AI request fail, the next run of the update (e.g. the workflow refreshing its PR the next day) opens a second AI request for the same work, which breaks FR-PRIOMIG-009.

## R1-04 Extract an `old_priorities <n>` helper and an `OLD_PRIORITY` regex constant in `core/bin/p

Extract an `old_priorities <n>` helper and an `OLD_PRIORITY` regex constant in `core/bin/priority-migration.sh` (lines 81, 122).

## R1-05 In `core/bin/priority-migration.sh:138-140`, pass `$TYPE_AI_REQUEST` and `$MOSCOW` to jq w

In `core/bin/priority-migration.sh:138-140`, pass `$TYPE_AI_REQUEST` and `$MOSCOW` to jq with `--arg` instead of repeating the literals.

## R1-06 In `core/bin/priority-migration.sh:194`, express the loose-issue filter as `all(...; . as

In `core/bin/priority-migration.sh:194`, express the loose-issue filter as `all(...; . as $l | $labels | index($l) | not)` over a named list, so its length is not repeated.

## R1-07 Consider adding `BASE_BUG_LABEL`/`FACTORY_UPDATE_LABEL` constants to `core/bin/lib.sh` and

Consider adding `BASE_BUG_LABEL`/`FACTORY_UPDATE_LABEL` constants to `core/bin/lib.sh` and using them in `core/bin/priority-migration.sh` (lines 152, 174, 194) and elsewhere.

## R1-08 In `install.sh` around line 356, build the migration's arguments once (`--dry-run` when DR

In `install.sh` around line 356, build the migration's arguments once (`--dry-run` when DRY=1) and call `priority-migration.sh` once.

## R1-09 In `tests/supervisor-priority.test.sh:491-494`, share the UPDATING '1.2' section matcher w

In `tests/supervisor-priority.test.sh:491-494`, share the UPDATING '1.2' section matcher with `tests/static.test.sh`, and narrow the `priority-migration.sh` exclusion to its mapping lines (for example with a marker comment).

## R2-01 Apply AIDEV_NAME consistently or drop it

**Problem:** `core/bin/priority-migration.sh:182` adds `AIDEV_NAME='ai-dev'`, but only line 190 uses it; lines 186 and 189 still use the literal `ai-dev`.

**Suggested work:** use the literal in all three places and remove the variable, or use `$AIDEV_NAME` in all three.
