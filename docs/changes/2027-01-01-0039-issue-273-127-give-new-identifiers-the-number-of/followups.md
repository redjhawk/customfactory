# Follow-ups of #273

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** the comment above `ID_TOKEN`/`ID_TAIL` (core/bin/gates.sh:10-14) does not say w

**Problem:** the comment above `ID_TOKEN`/`ID_TAIL` (core/bin/gates.sh:10-14) does not say which readings of an ambiguous token are accepted. For example, `FR-X-2026-01` counts as issue-numbered, and a subject ending in digits is fine because only the tail is tested.

**Suggested work:** add one line to the comment that names these cases, so nobody loosens `ID_TAIL` later.
