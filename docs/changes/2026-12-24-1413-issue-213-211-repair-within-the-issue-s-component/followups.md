# Follow-ups of #213

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 `component_context` (`core/bin/repair.sh:147`) rebuilds the list of editable paths from `$

`component_context` (`core/bin/repair.sh:147`) rebuilds the list of editable paths from `$tools` with `tr | sed | paste | sed`. Build it directly from the shared paths and `REPAIR_CODE_PATHS` with a small helper. That also removes the `<tools>` argument.

## R1-04 Rename `unbound` (`core/bin/repair.sh:144`) to something explicit such as `no_component_bo

Rename `unbound` (`core/bin/repair.sh:144`) to something explicit such as `no_component_bound`. Say in the `component_context` comment that `<tools>` is used only when no component is bound.

## R1-05 In the header comment of `core/bin/supervisor.mjs:14`, replace 'must pass the whole suite'

In the header comment of `core/bin/supervisor.mjs:14`, replace 'must pass the whole suite' with 'must pass the suite (the issue's component's, or every component's when none is bound)'.

## R2-01 Problem:** `run_suites` in `core/bin/repair.sh:222` turns errexit off in its flat branch (

**Problem:** `run_suites` in `core/bin/repair.sh:222` turns errexit off in its flat branch (`set +e; run_all_tests; return`) and never turns it back on. The header comment says it is 'Called with errexit on', and this line contradicts it. It is safe only because `check_fix` (line 209) calls it in a subshell.

**Suggested work:** use the same shape as the component loop: `set +e; run_all_tests; rc=$?; set -e; return "$rc"`. Another option is to run it in a subshell. Either way the function leaves errexit as it found it.

## R2-02 Problem:** `core/bin/repair.sh` repeats the errexit dance `set +e; x=$(...); rc=$?; set -e

**Problem:** `core/bin/repair.sh` repeats the errexit dance `set +e; x=$(...); rc=$?; set -e` three times (lines 208-211, 226-229, 251-254), and each copy has its own comment on bash's errexit-in-condition rule.

**Suggested work:** keep one shared comment near the top of the file explaining the rule, or add a small helper that runs a command with errexit on and captures its status. If a helper is added, apply it to setup_project as well, to keep the pattern consistent.
