# The installer owns only what its manifest lists

A future installer change without this constraint would "clean up" the target repository (remove stale skills from `.agents/skills/`, replace `.claude/skills` with a link, overwrite an edited prompt), as PDSF's installer does, and silently delete the project's own skills. The installer writes and removes only paths recorded in `.factory/manifest.tsv` with the hash it installed; a path whose current hash differs is the project's, and the new version goes beside it as `*.factory-new`. `tests/install.test.sh` is the executable form of this rule.
