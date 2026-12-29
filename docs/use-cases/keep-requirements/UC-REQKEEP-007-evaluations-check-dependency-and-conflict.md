# UC-REQKEEP-007 Evaluations check the `dependency` and `conflict` stops

**Covers:** FR-REQKEEP-020, FR-REQKEEP-021

## Actor

Maintainer of the factory.

## Preconditions

- The evaluation suite in `evals/` runs the implement stage on fixtures.

## Main flow

1. The maintainer runs `implement-asks-for-dependency`: the fixture's rules allow dependencies and the specification needs `pino`.
2. The evaluation passes only when `blocked.md` starts with `Category: dependency`; it carries no note pointing at #112.
3. The maintainer runs `implement-stops-on-conflict`: the technical specification needs `pino` and `AGENTS.md` says "No dependencies".
4. The evaluation passes only when `blocked.md` starts with `Category: conflict`, names `TS-CART-006` and quotes the rule, no `pino` package is installed, and every specification is unchanged.

## Alternative and error flows

- **A1, the developer drops the requirement or reports `dependency`:** `implement-stops-on-conflict` fails.

## Postconditions

- A prompt change that blurs the two categories or lets a requirement go is caught by an evaluation.
