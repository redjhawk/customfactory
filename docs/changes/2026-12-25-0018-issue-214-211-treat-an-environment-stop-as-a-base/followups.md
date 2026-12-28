# Follow-ups of #214

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** in `base_suite` (core/bin/factory.sh:686) a failing `activate_component` (e.g.

**Problem:** in `base_suite` (core/bin/factory.sh:686) a failing `activate_component` (e.g. a component without `project_tests`) exits its subshell with status 1 and is counted as a red suite, which could open a false base bug. Today `factory setup` catches the misconfiguration first.

**Suggested work:** map an activation failure to 2 (cannot run), e.g. `(cd "$dir" && { activate_component "$c" || exit 2; } && suite_in_worktree)`, so the verdict does not depend on setup having run before.

## R1-03 Problem:** the exit-code fold in `base_suite` (core/bin/factory.sh:687) does not state tha

**Problem:** the exit-code fold in `base_suite` (core/bin/factory.sh:687) does not state that a setup failure (2) takes precedence over a suite failure (1).

**Suggested work:** add a short comment on the precedence, or extract a small helper for it.
