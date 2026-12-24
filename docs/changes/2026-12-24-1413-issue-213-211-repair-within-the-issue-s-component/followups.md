# Follow-ups of #213

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 `component_context` (`core/bin/repair.sh:147`) rebuilds the list of editable paths from `$

`component_context` (`core/bin/repair.sh:147`) rebuilds the list of editable paths from `$tools` with `tr | sed | paste | sed`. Build it directly from the shared paths and `REPAIR_CODE_PATHS` with a small helper. That also removes the `<tools>` argument.

## R1-04 Rename `unbound` (`core/bin/repair.sh:144`) to something explicit such as `no_component_bo

Rename `unbound` (`core/bin/repair.sh:144`) to something explicit such as `no_component_bound`. Say in the `component_context` comment that `<tools>` is used only when no component is bound.

## R1-05 In the header comment of `core/bin/supervisor.mjs:14`, replace 'must pass the whole suite'

In the header comment of `core/bin/supervisor.mjs:14`, replace 'must pass the whole suite' with 'must pass the suite (the issue's component's, or every component's when none is bound)'.
