# Follow-ups of #87

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-06 Duplicated skip rules.** `skip_reason` in `core/bin/lib.sh:242` restates the small-change

**Duplicated skip rules.** `skip_reason` in `core/bin/lib.sh:242` restates the small-change and `FACTORY_SKIP_STAGES` rules of `stage_skipped` (`lib.sh:234`). Have `skip_reason` call `stage_skipped` for those cases (and pick `small change` or `skipped by configuration` from which rule matched), so each rule lives in one place.

## R1-07 Add a blank line between `stage_skipped` and the `skip_reason` comment in `core/bin/lib.sh

Add a blank line between `stage_skipped` and the `skip_reason` comment in `core/bin/lib.sh:238`.

## R1-08 In `skip_reason` (`core/bin/lib.sh:242`), give the `-1` sentinel of `comps` a name or a co

In `skip_reason` (`core/bin/lib.sh:242`), give the `-1` sentinel of `comps` a name or a comment, and group the per-stage rules into one `case` when the function is next touched.

## R1-09 Consider moving `PROGRESS_JQ` (`core/bin/progress.sh:21-98`) to a `progress.jq` file loade

Consider moving `PROGRESS_JQ` (`core/bin/progress.sh:21-98`) to a `progress.jq` file loaded with `jq -L`/`include`. That drops the SC2016 disable and the filter string-splicing in `progress_update`.

## R1-10 Optionally split `progress_update` (`core/bin/progress.sh:126`) into fetch, build and writ

Optionally split `progress_update` (`core/bin/progress.sh:126`) into fetch, build and write helpers. Its `set +e` is safe today only because `progress_apply` calls it in a command substitution, so document that or scope it with a subshell body `( ... )`.

## R1-11 Name the progress comment limits once (e.g. `PROGRESS_DETAIL_LINES=30`, `PROGRESS_MAX_BODY

Name the progress comment limits once (e.g. `PROGRESS_DETAIL_LINES=30`, `PROGRESS_MAX_BODY=60000`) in `core/bin/progress.sh` and use them in `last30`, `progress_update` and the `PROGRESS_DETAIL=$(… | tail -30)` lines of `core/bin/factory.sh`.

## R1-12 Consider passing the gate output as an argument (`stop_for_user … [detail]` → `progress_st

Consider passing the gate output as an argument (`stop_for_user … [detail]` → `progress_stop <reason> [detail]`) instead of the `PROGRESS_DETAIL` global (`core/bin/factory.sh:224,726,1083`, `core/bin/progress.sh:16,195`). A new stop path cannot then forget to set it.

## R2-01 TC-026 pins the folder-rules entry to the topmost CHANGELOG section

Issue: https://github.com/redjhawk/customfactory/issues/115

**Problem.** `tests/static.test.sh:168` checks the *topmost* `## ` section of `CHANGELOG.md` for 'folder command rule'. That holds only while 0.10.0 is the latest release. 0.11.0 had to add an unrelated bullet (`CHANGELOG.md:8`) to keep it green.

**Suggested work.** Make TC-026 look in the `## 0.10.0` section (or anywhere in the file). Then remove the bullet 'Nothing changes for folder command rules…' from the 0.11.0 entry.

**If left as is:** Every future release has to add a folder-command-rules line to its own CHANGELOG entry, or tests/static.test.sh fails on TC-026. So each changelog after 0.10.0 carries unrelated noise.

## R2-02 Split rule in three places.** `run_skips` (`core/bin/factory.sh:165`) bypasses `skip_reaso

**Split rule in three places.** `run_skips` (`core/bin/factory.sh:165`) bypasses `skip_reason` for split, and `skip_reason` (`core/bin/lib.sh:251-253` and `261-263`) has two split blocks. Let `skip_reason` resolve the 'components unknown' case for the run too, or pass an explicit argument, so the rule lives once.

## R2-03 In `skip_reason` (`core/bin/lib.sh:251` and `261`), fold the two split blocks into one con

In `skip_reason` (`core/bin/lib.sh:251` and `261`), fold the two split blocks into one condition ('components ≤ 1, or unknown and past techspec', after the parent rule). Comment the `-1` sentinel (see also R1-08).

## R2-05 Drop the trailing comment on `stop_back implement verify` in `core/bin/factory.sh:823`; th

Drop the trailing comment on `stop_back implement verify` in `core/bin/factory.sh:823`; the `stop_back` docstring already says it.
