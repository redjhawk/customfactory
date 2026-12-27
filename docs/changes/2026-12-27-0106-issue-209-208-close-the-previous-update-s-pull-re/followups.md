# Follow-ups of #209

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 `templates/github/workflows/factory-update.yml:119` and `:140-142`: consider one `notice_o

`templates/github/workflows/factory-update.yml:119` and `:140-142`: consider one `notice_of <tag>` function that matches the exact title, used for both the new notice and the outdated ones.

## R1-03 `tests/update-supersede.test.sh:33` cuts the workflow reader out of `tests/update-ref.test

`tests/update-supersede.test.sh:33` cuts the workflow reader out of `tests/update-ref.test.sh` with awk. Move the reader into a shared helper (for example `tests/lib/wf.mjs`) and have both tests use it.

## R2-02 Problem:** `docs/specifications/update-supersede/technical.md:28-29` repeats the line 'For

**Problem:** `docs/specifications/update-supersede/technical.md:28-29` repeats the line 'For each `close_prs` entry `(n, oldtag)`:'.

**Suggested work:** delete one of the two lines.
