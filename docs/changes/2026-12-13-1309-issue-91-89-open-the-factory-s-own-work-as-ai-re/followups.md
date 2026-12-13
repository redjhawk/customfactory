# Follow-ups of #91

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Reuse the AI request of a base bug whose creation failed

Issue: https://github.com/redjhawk/customfactory/issues/143

**Problem:** `wait_for_base_fix` (`core/bin/factory.sh:639-656`) opens the `priority:must` AI request, then the base bug. If the base bug cannot be created, the run dies and the AI request stays open with no work; the rerun finds no open `base-bug` and opens a second AI request.

**Suggested work:** before `open_ai_request must …`, reuse an open `type:ai-request` issue whose body carries `<!-- factory-priority: must -->` and no `Work: #` line, or record the AI request number in the change folder before creating the base bug (as `followups.md` does for follow-ups). Add a test that reruns after a failed base-bug creation and expects no second AI request.

**If left as is:** Every rerun after a failed base-bug creation opens one more `priority:must` AI request with no work, so the owner's queue fills with empty `must` requests that they have to close by hand, against FR-AIREQ-005.

## R1-02 Link a base bug to its AI request before adding the factory label

Issue: https://github.com/redjhawk/customfactory/issues/144

**Problem:** in `wait_for_base_fix` (`core/bin/factory.sh:654-655`), `finish_ai_request "$ai" "$bug"` runs after `gh issue edit "$bug" --add-label "$FACTORY_LABEL" … || die`. A failure there leaves the base bug unlinked forever, since the rerun reuses it and skips the creation branch.

**Suggested work:** call `finish_ai_request "$ai" "$bug"` right after the base bug is created, before the label edit that may die; update the order in `docs/specifications/ai-requests/technical.md` (Base bug section). Add a test where the label edit fails and the base bug is still a sub-issue of its AI request.

**If left as is:** When adding the factory label fails, the base bug is never made a sub-issue of its AI request, so the supervisor treats it as a loose issue: it is not ordered first (FR-AIREQ-011) and its AI request shows a `must` line with no work.

## R1-03 Retry an AI request without its priority label only when the label is missing

Issue: https://github.com/redjhawk/customfactory/issues/145

**Problem:** `core/bin/lib.sh:528-529` retries `gh issue create` without `--label priority:$priority` whenever the first call fails, for any reason.

**Suggested work:** after `ensure_priority_label`, check that `priority:$priority` exists (`gh label list --search` or `gh api repos/{owner}/{repo}/labels/priority:$priority`) and call `gh issue create` once with the labels that exist. Add a test where the first create fails with the label present and expect no second create.

**If left as is:** A timeout or 5xx after GitHub created the issue makes the factory open a second AI request with no priority label; its work is then gated as `no priority` and the summary says `set by the owner` although the owner did nothing.

## R1-05 `kind_rule` (`core/bin/factory.sh:1087-1094`) and `priority_for_kind` (`core/bin/lib.sh:51

`kind_rule` (`core/bin/factory.sh:1087-1094`) and `priority_for_kind` (`core/bin/lib.sh:510-512`) both switch on the triage kind. Build the rule text from the kind name for the known kinds (one branch plus the fallback), or keep the kind → priority and rule mapping in one place.

## R1-06 Extract from `create_followups` (`core/bin/factory.sh:1035-1052`) a helper that opens the

Extract from `create_followups` (`core/bin/factory.sh:1035-1052`) a helper that opens the AI request or reuses the one recorded in `followups.md` and prints it, so the loop reads as decide parent, create issue, record.

## R1-07 Add a comment next to `BASE_BUG_LABEL` in `core/bin/supervisor.mjs:65` and `core/bin/facto

Add a comment next to `BASE_BUG_LABEL` in `core/bin/supervisor.mjs:65` and `core/bin/factory.sh:632` saying the two values must match.

## R1-08 Rename `STATE_NAMES` (`core/bin/supervisor.mjs:414`) to say it is the priority state shown

Rename `STATE_NAMES` (`core/bin/supervisor.mjs:414`) to say it is the priority state shown on an `ai-request` summary line, or format the state inline at line 426.

## R1-09 Pass `isAi` and `isBaseBug` to `requestFocus` (`core/bin/supervisor.mjs:440`) as an option

Pass `isAi` and `isBaseBug` to `requestFocus` (`core/bin/supervisor.mjs:440`) as an options object, and name the `kinds` values (`'base-bug'`, `'ai-request'`, `'owner'`) as constants.
