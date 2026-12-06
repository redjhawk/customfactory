# UC-SETUP-003: Setup stops on a failing component or an invalid declaration

**Covers:** FR-SETUP-007, FR-SETUP-008

## Actor

Workflow (its *Prepare* step), or the owner running `factory setup` by hand.

## Preconditions

- `.factory/config.sh` declares `FACTORY_COMPONENTS`.

## Main flow (a component's `project_setup` fails)

1. The actor runs `factory setup`.
2. The factory prepares the components in order (see UC-SETUP-002).
3. A component's `project_setup` exits with a non-zero status.
4. The factory stops: it runs no later component.
5. The factory prints an error that names the failed component and exits with a non-zero status.
6. The workflow's *Prepare* step fails and the run does not start.

## Alternative and error flows

- **2a. The declaration is invalid** (a malformed entry, or a declared component without its `component_<name>` function):
  1. The factory prints the same error message the other factory commands give for that problem.
  2. No component's `project_setup` runs.
  3. The factory exits with a non-zero status, and the *Prepare* step fails.

## Postconditions

- Components before the failed one are prepared; the failed one and later ones are not.
- The owner sees from the log which component failed, or which declaration is invalid.
