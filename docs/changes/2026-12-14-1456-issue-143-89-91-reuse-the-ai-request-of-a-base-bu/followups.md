# Follow-ups of #143

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `docs/specifications/ai-requests/technical.md:104` maps "TC-001 to TC-009" of c

**Problem:** `docs/specifications/ai-requests/technical.md:104` maps "TC-001 to TC-009" of change #143 to `tests/ai-requests.test.sh`, but that change has no TC-009 (its cases are TC-001 to TC-008 and TC-010).

**Suggested work:** write "TC-001 to TC-008" in that line.

## R1-02 Problem:** the AI request body format (`<!-- factory-priority: <p> -->` marker, `Work: #<n

**Problem:** the AI request body format (`<!-- factory-priority: <p> -->` marker, `Work: #<n>` line) is spelled out in `open_ai_request`, `finish_ai_request` and `find_empty_base_ai_request` (`core/bin/lib.sh:526-568`).

**Suggested work:** share the marker and the `Work: #` prefix through constants or small helpers next to `open_ai_request`, so writer and finder cannot diverge.

## R1-03 Problem:** `MUST_BODY` in `tests/ai-requests.test.sh:916` is a hand-written copy of the bo

**Problem:** `MUST_BODY` in `tests/ai-requests.test.sh:916` is a hand-written copy of the body `open_ai_request` writes and already differs from it (no paragraph about the `type:technical` sub-issue).

**Suggested work:** build the fixture body from the real `open_ai_request` output (or from a first failed run, as TC-001 does), so the reuse fixtures follow the real format.
