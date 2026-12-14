# UC-LAUNCH-007: Learn how to launch a run from the documentation

**Covers:** FR-LAUNCH-015

## Actor

Owner.

## Preconditions

- The owner has the installed project and its documentation.

## Main flow

1. The owner reads `README.md`, `docs/OPERATING.md`, `docs/GITHUB.md`, `docs/CONFIGURATION.md` and `core/docs/WORKFLOW.md`.
2. Each describes launching by the supervisor's queue, by dispatch of `factory.yml` with an issue number, or by `factory run <n>`.
3. They say that an owner comment on an issue in the factory resumes its run.
4. The owner reads the factory block of `AGENTS.md` (from `templates/agents-block.md`) and finds the same rules.
5. Nowhere is the owner told to add a factory label, and `FACTORY_LABEL` is not mentioned.

## Alternative and error flows

- **1a. The owner looks for the change in `CHANGELOG.md`:** an entry describes it.
- **5a. The owner looks in `core/`, `skills/` or `templates/`:** they do not mention `FACTORY_LABEL` either.

## Postconditions

- The owner can launch, resume and configure runs without a factory label.
