Step: patch

### Changes

- The factory reads the log of a failed check again when it holds colours: recent versions of `gh` refuse to print such a log unless asked to, and the run stopped for the owner instead of going back to implementation.
