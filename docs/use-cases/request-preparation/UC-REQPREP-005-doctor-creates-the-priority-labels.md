# UC-REQPREP-005: `factory doctor` creates the priority labels

**Covers:** FR-REQPREP-008

## Actor

Owner.

## Preconditions

- `gh` is authenticated for the project's GitHub repository.
- `priority:must` exists in a custom colour; the three other priority labels do not exist.

## Main flow

1. The owner runs `factory doctor`.
2. Doctor reports `priority:must` as present and leaves it unchanged, colour and description included.
3. Doctor creates `priority:should`, `priority:could` and `priority:wont` and reports each one.
4. The other checks run as usual.

## Alternative and error flows

- **3a. GitHub refuses a label:** doctor warns with the label's name and the `gh label create` command to run; the other checks go on.
- **1a. All four exist:** doctor reports each as present and changes nothing.

## Postconditions

- The four priority labels exist; existing ones are unchanged.
