# UC-TESTSUITE-004: A factory run with FACTORY_HOME keeps using that configuration

## Actor

Factory workflow (or owner) starting a run.

## Preconditions

- `FACTORY_HOME` is set to an installed factory folder with its own `config.sh`.

## Main flow

1. The actor starts `factory run <issue>` or `factory repair <issue>`.
2. The factory loads the configuration of `FACTORY_HOME`, not the one next to the running script.
3. The run proceeds with that configuration, so a change cannot rewrite its own pipeline.

## Alternative and error flows

- A1. `FACTORY_HOME` is unset: the factory loads the configuration as before.

## Postconditions

- Making the tests independent of `FACTORY_HOME` did not change how real runs resolve it.

## Covers

FR-TESTSUITE-005
