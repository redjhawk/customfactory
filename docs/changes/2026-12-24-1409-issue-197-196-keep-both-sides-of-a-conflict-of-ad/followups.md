# Follow-ups of #197

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-05 Problem:** resolve_conflicts, keep_both_locked and merge_conflict_stop share the globals M

**Problem:** resolve_conflicts, keep_both_locked and merge_conflict_stop share the globals MERGE_STOP_FILES and BOTH_FILES (core/bin/factory.sh:543, core/bin/mergeboth.sh:88).

**Suggested work:** describe the globals in one comment where they are first used, or return the lists on stdout.

## R1-06 Problem:** core/bin/factory.sh:557 fills MERGE_STOP_FILES when keep_both_locked fails with

**Problem:** core/bin/factory.sh:557 fills MERGE_STOP_FILES when keep_both_locked fails without naming a file, and then reports an I/O failure as "a side changed existing test lines".

**Suggested work:** have keep_both_locked (core/bin/mergeboth.sh:89, 99) set MERGE_STOP_FILES on every failure path, and drop the fallback in the caller.

## R1-07 Problem:** keep_both_file and keep_both_locked (core/bin/mergeboth.sh:68-105) repeat `rm -

**Problem:** keep_both_file and keep_both_locked (core/bin/mergeboth.sh:68-105) repeat `rm -rf "$dir"` on every exit path.

**Suggested work:** use a single exit point or a small cleanup wrapper.

## R2-02 Problem:** `renamed_conflict` in tests/base-merge.test.sh:428-435 leaves the empty tempora

**Problem:** `renamed_conflict` in tests/base-merge.test.sh:428-435 leaves the empty temporary directory `$d` behind when `git worktree add` fails, and cleans up on more than one path.

**Suggested work:** remove `$d` on every path (a `trap` or one cleanup at the end) when the test file is next edited.
