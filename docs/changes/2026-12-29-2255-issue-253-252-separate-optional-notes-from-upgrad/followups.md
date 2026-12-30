# Follow-ups of #253

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `core/bin/update.sh:95` demotes each notes heading with its own sed clause (`s/

**Problem:** `core/bin/update.sh:95` demotes each notes heading with its own sed clause (`s/^### Upgrade notes/.../; s/^### Optional notes/.../`), and the header comment on line 13 runs past the width of the lines around it.

**Suggested work:** fold the two clauses into one rule, e.g. `s/^### \(Upgrade\|Optional\) notes/#### \1 notes/`, and re-wrap line 13.

## R1-02 Problem:** the `apply` usage line in the header comment of `tools/release.sh:23-24` is lon

**Problem:** the `apply` usage line in the header comment of `tools/release.sh:23-24` is longer than the other header lines.

**Suggested work:** re-wrap it to the width of the surrounding comment lines.
