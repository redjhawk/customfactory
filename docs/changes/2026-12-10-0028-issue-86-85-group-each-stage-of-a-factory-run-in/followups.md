# Follow-ups of #86

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `group_open` in `core/bin/lib.sh:39-49` leaves `LOG_GROUP_OPEN=0` in the local

**Problem:** `group_open` in `core/bin/lib.sh:39-49` leaves `LOG_GROUP_OPEN=0` in the local branch, relying on `group_close` being a no-op; the reader has to look at both functions to see it.

**Suggested work:** add a one-line comment in the local branch of `group_open` saying that a local header opens nothing to close.

## R1-02 Problem:** `normalized()` in `tests/log-groups.test.sh:184-186` hardcodes the issue number

**Problem:** `normalized()` in `tests/log-groups.test.sh:184-186` hardcodes the issue numbers 66 and 67 (`s/\b6[67]\b/N/g`), coupling the helper to the two scenarios that call it (line 270).

**Suggested work:** pass the issue number as an argument to `normalized` and build the sed substitution from it.
