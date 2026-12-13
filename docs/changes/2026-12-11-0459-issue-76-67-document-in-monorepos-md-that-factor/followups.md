# Follow-ups of #76

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** TC-032 (`tests/static.test.sh:271`, `:284`, `:287`) says it checks the "compone

**Problem:** TC-032 (`tests/static.test.sh:271`, `:284`, `:287`) says it checks the "component function list" for `factory setup`, but it reads the line after `**Per component**`, which is the `project_setup` bullet that TC-033 already checks. It also relies on the two lines staying next to each other.

**Suggested work:** rename TC-032 and its `lacks` label so they say "the bullet under Per component", or drop the `after_per` part and keep only the toolchain-step check.

## R1-02 Problem:** in TC-037, the clause at `tests/static.test.sh:308-309` (`which runs` without `

**Problem:** in TC-037, the clause at `tests/static.test.sh:308-309` (`which runs` without `every component`) is dead code, because the `lacks` check on :307 already requires `every component`.

**Suggested work:** remove the redundant `grep … && ! grep …` clause.

## R1-04 Problem:** the CHANGELOG check of #76 (`tests/static.test.sh:335`) is named "#76 …" with n

**Problem:** the CHANGELOG check of #76 (`tests/static.test.sh:335`) is named "#76 …" with no TC ID, unlike its neighbours.

**Suggested work:** give it the next free number (TC-040) in the name and in the catalogue's traceability.
