# UC-UPDATEREF-004 Repository variables reach the update as data

**Covers:** FR-UPDATEREF-006, FR-UPDATEREF-008

## Actor

Owner.

## Preconditions

- The repository variable `FACTORY_GIT_NAME` is `O'Brien "x"`; `FACTORY_GIT_EMAIL` and `FACTORY_UPDATES` are set.

## Main flow

1. The daily run or a manual run of `factory-update` finds a new release and updates.
2. The workflow's steps read the input and the variables from the environment, not from `${{ … }}` expressions in their shell code.
3. The update commit's author name is exactly `O'Brien "x"` and its email is exactly `FACTORY_GIT_EMAIL`.

## Alternative and error flows

- **A1, other values:** a value with spaces, quotes or shell metacharacters behaves the same: it is used verbatim and the commands the step runs are the same as with any other value.

## Postconditions

- The commit has the exact author the owner configured, and no variable changed the commands that ran, so none could reach `FACTORY_TOKEN`.
