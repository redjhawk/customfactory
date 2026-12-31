# Follow-ups of #111

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Duplicated eval data.** The logger regex `pino|winston|bunyan|log4js` and the `sed` that r

**Duplicated eval data.** The logger regex `pino|winston|bunyan|log4js` and the `sed` that removes 'No dependencies: do not add any.' from AGENTS.md are copied across the techspec dependency scenarios in `evals/scenarios/techspec-*/scenario.sh`. Move them into `evals/lib.sh` (for example `LOGGER_RE` and a fixture helper).

## R1-03 Two copies of the pino question.** `evals/lib.sh` (DEP_QUESTION, around line 156) and `tes

**Two copies of the pino question.** `evals/lib.sh` (DEP_QUESTION, around line 156) and `tests/dependency-question.test.sh:169` (Q_PINO) hold similar question text. Add a comment saying they differ on purpose, or build one from the other.

## R1-04 Implicit side effects of `logging_change`.** In `evals/lib.sh` (around line 130), list eve

**Implicit side effects of `logging_change`.** In `evals/lib.sh` (around line 130), list every side effect in the header comment: it rewrites package.json, appends FR-CART-005/006, writes testcases.md, commits, and writes `$EVAL_RUN_DIR/base.ref`. Or rename the function to say what it prepares.

## R1-05 Wording-coupled prompt checks.** `tests/dependency-question.test.sh:46-85` greps the promp

**Wording-coupled prompt checks.** `tests/dependency-question.test.sh:46-85` greps the prompt for lists of synonyms, so a harmless rewording of `core/prompts/techspec.md` can break the test. Keep the meaningful anchors. Tighten the negative filter on line 64: `grep -viE 'never|not|no '` drops any line that contains 'no '.

## R1-06 Loose anchors in the doc checks.** In `tests/dependency-question.test.sh:43` and `:107`, a

**Loose anchors in the doc checks.** In `tests/dependency-question.test.sh:43` and `:107`, anchor the assertions on the 'New packages.' rule of `core/prompts/techspec.md` and on the techspec table row of WORKFLOW.md, so a neighbouring block cannot satisfy them.

## R1-07 Silent failures in `check`.** `tests/dependency-question.test.sh:18` discards output. For

**Silent failures in `check`.** `tests/dependency-question.test.sh:18` discards output. For TC-003 (line 110) and the changelog guard (line 140), report the reason through `expect` or print the command's output on failure.

## R2-01 Optional simplification: in `evals/scenarios/techspec-asks-for-dependency/scenario.sh` che

Optional simplification: in `evals/scenarios/techspec-asks-for-dependency/scenario.sh` check() (lines 19-20), and in the declined-alternative scenario, call `all_technical` once (`all=$(all_technical)`) and reuse the result in both `lacks` checks.

## R8-03 Problem:** the busy flag of an ended wait (relaunch with `endedWait`) is set in three plac

**Problem:** the busy flag of an ended wait (relaunch with `endedWait`) is set in three places in `main()` of `core/bin/supervisor.mjs`: cleared at line 1306, set again in the planEndedWaits block (1329-1333), and taken back by `busy -= 1` in the probe-failure branch (1376-1378).

**Suggested work:** decide the ended wait's place once, in the planEndedWaits block, and give it back through one helper like `releasePlace()`. Do the same for the update retries so the two paths stay symmetric.
