# Follow-ups of #212

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `requestFocus` (`core/bin/supervisor.mjs:507`) is exported only for tests; `pla

**Problem:** `requestFocus` (`core/bin/supervisor.mjs:507`) is exported only for tests; `planQueue` (`core/bin/supervisor.mjs:436-437`) wires `chooseFocus` and `holdOthers` itself, so the two places repeat the same wiring.

**Suggested work:** have `planQueue` build on one shared helper that returns `{ ready, held, focus, waitingRequests }`, with `requestFocus` as a thin view of it. Or test through `planQueue` and drop the wrapper, and update the technical specifications that name `requestFocus`.

## R1-02 Problem:** in the `planQueue` doc comment (`core/bin/supervisor.mjs:420`), the `waits:` li

**Problem:** in the `planQueue` doc comment (`core/bin/supervisor.mjs:420`), the `waits:` line reads like a stray note.

**Suggested work:** fold it into the description sentence (e.g. "waits: the issues in the factory that wait for a person (waitsForPerson), passed to the focus choice"), keeping Returns last.

## R1-03 Problem:** in `main()` (`core/bin/supervisor.mjs:1119-1131`), the try/catch covers `decide

**Problem:** in `main()` (`core/bin/supervisor.mjs:1119-1131`), the try/catch covers `decide()` as well as the GitHub reads, so a logic error is labelled `state unreadable`. The explanatory comment sits away from the catch.

**Suggested work:** narrow the try to `comments`, the `issue view` of the waited-for issue and `relevantRuns`, then call `decide` outside it. Or reword the `why` to something like `state could not be decided`. Move the comment next to the catch.

## R1-04 Problem:** `chooseFocus` and `requestFocus` (`core/bin/supervisor.mjs:507-517`) take 7 pos

**Problem:** `chooseFocus` and `requestFocus` (`core/bin/supervisor.mjs:507-517`) take 7 positional parameters (candidates, inFactory, requestOf, rankOfRequest, isAi, isBaseBug, waits).

**Suggested work:** pass one options object, like `planQueue` does, if these functions are touched again.
