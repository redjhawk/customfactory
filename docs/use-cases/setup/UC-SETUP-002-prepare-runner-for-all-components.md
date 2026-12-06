# UC-SETUP-002: Prepare the runner for every declared component

**Covers:** FR-SETUP-002, FR-SETUP-003, FR-SETUP-004, FR-SETUP-005, FR-SETUP-006

## Actor

Workflow (its *Prepare* step, before the change is bound to a component), or the owner running `factory setup` by hand.

## Preconditions

- `.factory/config.sh` declares `FACTORY_COMPONENTS` and a `component_<name>` function for each entry.
- Some components define a `project_setup` (for example fetching dependencies for offline tests).

## Main flow

1. The actor runs `factory setup`.
2. The factory loads `config.sh` and validates the components declaration.
3. For each component, in the order of `FACTORY_COMPONENTS`:
   1. The factory prints a line naming the component.
   2. The factory activates the component, so its own settings and functions apply and no other component's do.
   3. The factory runs the component's `project_setup` from the repository root.
4. After the last component the factory exits with status 0.

## Alternative and error flows

- **3c-a. A component defines no `project_setup`:** its line is printed, nothing runs for it, and the next component follows.
- **No component defines a `project_setup`:** one line per component is printed and the status is 0.
- **A `project_setup` defined outside every component function:** it is ignored and does not run.

## Postconditions

- Every component's `project_setup` has run, in declared order, each with its own settings.
- Offline `project_tests` of every component can run on the machine.
