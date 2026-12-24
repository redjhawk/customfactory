# UC-UPDATEREF-005 The offline check guards the workflow file

**Covers:** FR-UPDATEREF-006, FR-UPDATEREF-007

## Actor

Factory maintainer.

## Preconditions

- The offline tests run with `tests/run.sh`.

## Main flow

1. The maintainer runs the offline tests on the delivered `templates/github/workflows/factory-update.yml`.
2. The test finds no `${{ … }}` expression of an input (`inputs.…`, `github.event.inputs.…`) or a variable (`vars.…`) inside a `run:` block.
3. The test passes.

## Alternative and error flows

- **E1, an expression is added:** someone puts `${{ inputs.ref }}` or `${{ vars.FACTORY_UPDATES }}` in a `run:` block. The test fails and names the expression.

## Postconditions

- A later edit cannot bring the pattern back unnoticed.
