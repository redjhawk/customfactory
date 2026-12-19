# Follow-ups of #145

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** `priority_label_missing "$priority" || label_args+=(...)` in `core/bin/lib.sh:5

**Problem:** `priority_label_missing "$priority" || label_args+=(...)` in `core/bin/lib.sh:540` reads inverted, and `ensure_priority_label` (line 500) already tries the label before a second `gh label list` lookup.

**Suggested work:** rename the function to something like `priority_label_known_missing`, or use an explicit `if`. Consider letting `ensure_priority_label` report whether the label exists, which saves the extra call.

## R1-03 Problem:** TC-011 (`tests/ai-requests.test.sh:1331`) ties the CHANGELOG check to the exact

**Problem:** TC-011 (`tests/ai-requests.test.sh:1331`) ties the CHANGELOG check to the exact wording 'no longer retried without its priority label'.

**Suggested work:** when changelog checks are next revised, consider a looser match (for example a few key words in the release's section) so that rewording the entry does not break the test.

## R1-04 Problem:** the #145 helpers `ai_creates`/`with_priority`/`without_priority` (`tests/ai-req

**Problem:** the #145 helpers `ai_creates`/`with_priority`/`without_priority` (`tests/ai-requests.test.sh:1174-1192`) parse `--label`/`-l` from the recorded gh calls, which repeats the fake's own argument parsing.

**Suggested work:** have the fake gh record the labels of each create attempt (successful or not) in a structured file, and assert on that file.
