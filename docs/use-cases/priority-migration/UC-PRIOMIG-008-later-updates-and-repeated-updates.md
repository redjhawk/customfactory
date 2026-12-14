# UC-PRIOMIG-008: an update from the migration release makes no migration, a repeated one changes nothing twice

**Covers:** FR-PRIOMIG-001, FR-PRIOMIG-009, FR-PRIOMIG-012

## Actor

Owner, or the `factory-update` workflow.

## Preconditions

- Case A: the installed version is the migration release or later.
- Case B: the installed version is older than the migration release and an update already migrated the issues (for example the workflow refreshing its pull request the next day).

## Main flow

1. In case A, the actor runs `factory update` to a later version; nothing changes on GitHub and the notice has no migration section.
2. In case B, the actor runs the update again; no label is changed and no AI request is opened.
3. The section lists the requests as they now are: #10 and #11 as kept, and the AI requests opened earlier hold their issues.

## Alternative and error flows

- **2a. The owner changed a label since the first run:** the new state is what is listed, and a MoSCoW label the owner set is kept.

## Postconditions

- No issue is migrated twice.
