# Follow-ups of #207

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 core/bin/supervisor.mjs:594 and 602-615: drop the redundant `?? undefined` in relevantRuns

core/bin/supervisor.mjs:594 and 602-615: drop the redundant `?? undefined` in relevantRuns (cutByLimit already rejects null via Number.isFinite) and add a short comment in jobTimeLimit on the `undefined` = not read yet / `null` = unreadable states.

## R1-03 core/bin/supervisor.mjs:609: log one line (for example to stderr) when `gh api` fails to r

core/bin/supervisor.mjs:609: log one line (for example to stderr) when `gh api` fails to read the factory workflow, so that a pass where every limit-cut run falls back to 'cancelled by hand' can be diagnosed.
