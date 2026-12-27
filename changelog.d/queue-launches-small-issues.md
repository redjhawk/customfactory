Step: patch

### Changes

- The supervisor's queue launches issues labelled `factory:small`. It took the label for a stage label and passed over them without a word in its log.
- An issue the supervisor gives up on keeps its `factory:small` label.
