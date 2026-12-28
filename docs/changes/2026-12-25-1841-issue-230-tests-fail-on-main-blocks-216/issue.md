# Issue #230 Tests fail on main (blocks #216)

The whole test suite must pass on `main`, and today it fails. This blocks the agent factory on #216: its developer reported the failures and the factory reproduced them on `main` at 36ceb5d.

Fix the code or the tests on `main` so that the whole suite passes (tests/run.sh (all offline tests); bash tests/<name>.test.sh for one file; node --test tests/*.test.mjs), keeping the behaviour that the functional specifications define.

## Output on main

~~~
✔ TC-025 a wont request with an issue still in the factory does not hold the must request back (0.105418ms)
✔ TC-027 base bugs and loose issues are candidates, not gated, with no request in focus (0.072088ms)
✔ TC-027 with a request in focus, base bugs and loose issues come after its use cases and are not held (0.075683ms)
✔ TC-027 base bugs and loose issues show no priority in the queue line (0.084116ms)
✔ TC-028 a base bug older than every use case still comes after them (0.104537ms)
✔ TC-029 with FACTORY_QUEUE_BY_REQUEST=off, use cases of several requests are candidates, by priority (0.081402ms)
✔ TC-029 with FACTORY_QUEUE_BY_REQUEST=off, gating stays and no use case is held by a focus (0.058578ms)
✔ TC-030 with FACTORY_QUEUE_BY_REQUEST=off, every priority and hold reason still appears (0.160561ms)
✔ TC-031 a use case whose request cannot be read is a candidate after the request candidates, with no reason (0.108412ms)
✔ TC-031 a use case whose request cannot be read shows no priority (0.072248ms)
✔ TC-032 the queue line writes (must), (should), (could) after the number, and a loose issue bare (0.082664ms)
✔ TC-042 with nothing in the factory, the highest priority among requests with a candidate is in focus (0.082674ms)
✔ TC-042 with equal priorities, the lowest-numbered request with a candidate is in focus (0.057266ms)
✔ TC-037 the launch comment is the supervisor's and quotes no priority label (0.08065ms)
✔ TC-037 the launch comment of an issue with a legacy priority label does not quote it (0.095804ms)
✔ #91 TC-011 an AI request is never a candidate; its work is (0.070165ms)
✔ #91 TC-011 the work of an AI request relabelled wont is not launched, "priority won't" (0.072219ms)
✔ #91 TC-011 the work of an AI request with priority:must and priority:should is "conflicting priority labels" (0.051917ms)
✔ #91 TC-011 the work of an AI request without a priority label is "no priority" (0.045278ms)
✔ #91 TC-011 the work of an AI request waits while an owner request has an issue in the factory (0.089764ms)
✔ #91 TC-011 an AI request without work is never in focus (0.06655ms)
✔ #91 TC-012 base bug #133 of a could AI request comes before the use case of must request #118 (0.114742ms)
✔ #91 TC-012 a base bug comes first whether its AI request is must, should or could (0.095283ms)
✔ #91 TC-012 request #118 in focus, with an issue in the factory, does not hold the base bug (0.076384ms)
✔ #91 TC-012 the AI request of a base bug is never the request in focus (0.075903ms)
✔ #91 TC-012 a base bug alone puts no request in focus (0.056936ms)
✔ #91 TC-012 a base bug whose AI request is wont, unlabelled or conflicting is not launched, with that reason (0.424236ms)
✔ #91 TC-013 between an owner request and an AI request, both should, the owner's is in focus (0.117016ms)
✔ #91 TC-013 an owner request with a higher number than the AI request still goes first (0.072318ms)
✔ #91 TC-013 a must AI request goes before a should owner request (0.064256ms)
✔ #91 TC-013 of two AI requests at the same priority, the lowest number is in focus (0.066018ms)
✔ #91 TC-014 at the same priority, the owner's candidate goes before the AI request's, whatever its place, age and ranking (0.085278ms)
✔ #91 TC-014 different priorities keep the priority order: a must AI request's work before a should owner use case (0.079299ms)
✔ #91 TC-014 within each request the sub-issue place still applies (0.070746ms)
✔ #91 TC-015 one summary line per open AI request: its priority and who set it (0.316885ms)
✔ #91 TC-015 an AI request without the factory's marker is set by the owner (0.076525ms)
✔ #91 TC-015 with no AI request open, there is no AI request line (0.05304ms)
✔ #91 TC-016 the queue line shows the base bug first as "(base bug)", then the AI request's work as "(should, ai-request)" (0.090025ms)
✔ #91 TC-016 owner candidates keep their format next to AI request candidates (0.07961ms)
✔ #91 TC-016 the work of a could AI request shows "(could, ai-request)", a base bug alone "(base bug)" (0.115063ms)
✔ #92 TC-009 the issues in the factory are those with a stage label and no factory-hold (0.148462ms)
✔ #92 TC-009 factory:small or factory:tickets next to a stage label does not take the issue out of the factory (0.056865ms)
✔ #92 TC-012 the stopped issues in the factory are resumed as before, in order of number; one without a stage label or on hold is not (0.158998ms)
✔ #92 TC-013 of two stopped issues labelled ai-dev, only the one with a stage label is looked up for a resumption (0.112198ms)
✔ #92 TC-013 removing ai-dev from an issue in the factory changes nothing (0.070766ms)
✔ #92 TC-019 a use case labelled ai-dev, of a should request in focus, is a candidate like one without it (0.107601ms)
✔ #92 TC-019 a use case labelled ai-dev and factory-hold is still held (0.058117ms)
✔ #92 TC-019 ai-dev on the request itself changes nothing (0.060891ms)
✔ #207 TC-001 a run cut at its 240-minute limit 20 minutes ago, no stop, is relaunched as a crash, first counted retry (0.121982ms)
✔ #207 TC-001 a run cut by its time limit is decided exactly like the same run ended failure (0.099609ms)
✔ #207 TC-002 a run cut by its time limit is retried after 15, 30 and 45 minutes counted from its end (0.216294ms)
✔ #207 TC-003 a run cut by its time limit after three counted relaunches on the same stage and round is repaired (0.130986ms)
✔ #207 TC-003 relaunches at another stage do not count: the cut run is relaunched, attempt 1 (0.090896ms)
✔ #207 TC-004 a job that ran 250 or exactly 240 minutes is cut by its 240-minute limit; 239 minutes is cancelled by hand (0.099639ms)
✔ #207 TC-004 the minutes a run's job ran are the longest of its jobs, from their start and end (0.111176ms)
✔ #207 TC-011 a job without a start or an end time gives no duration (0.070115ms)
✔ #207 TC-011 a job with the zero time gh writes for an unset start or end gives no duration (0.094231ms)
✔ #207 TC-011 a job that ends before it starts gives no duration (0.064337ms)
✔ #207 TC-004 the job time limit is the timeout-minutes of the factory workflow, the largest of its jobs (0.176624ms)
✔ #207 TC-011 a workflow without timeout-minutes, or with it only in a comment, gives no job time limit (0.053821ms)
✔ #207 TC-005 a run cut by its time limit 5 minutes ago waits for its first retry, busy (0.110635ms)
✔ #207 TC-005 the wait of a cut run reads like the wait of a failed run, never "last run cancelled, no stop" (0.081311ms)
✔ #207 TC-006 a run cancelled by hand after 37 minutes is never relaunched, not busy, and waits for the owner (0.070556ms)
✔ #207 TC-007 a run cancelled by hand does not take a place (0.06692ms)
✔ #207 TC-008 a blocked stop marker after a cancelled run decides, whatever the run lasted, as after a failed run (0.101953ms)
✔ #207 TC-008 an error stop marker after a cancelled run gets the usual retry, whatever the run lasted (0.093801ms)
✔ #207 TC-008 a stop marker older than the cancelled run does not decide (0.075753ms)
✔ #207 TC-009 a usage-limit stop marker after a run cancelled by hand relaunches after the reset, as for any run (0.106029ms)
✔ #207 TC-010 a cancelled run without job facts is not relaunched, not busy, and not taken as cut by its time limit (0.063134ms)
✔ #207 TC-011 a cancelled run whose job duration or job time limit is unknown is handled as cancelled by hand (0.097847ms)
✔ #207 TC-012 an owner comment after a cancelled run is handled as today, whatever the run lasted (0.109204ms)
✔ #207 TC-013 after a cut run was relaunched, the next run decides under the usual rules (0.130275ms)
ℹ tests 157
ℹ suites 0
ℹ pass 157
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 251.446352
~~~

## Report of the developer of #216

Category: base-branch

The blocking finding R1-01 is fixed (see `tests/changelog-guard.sh` and pattern 6 of `docs/specifications/changelog-checks/technical.md`), but the whole suite fails on a test that is not in `tests.lock`:

- `tests/merge-update-docs.test.sh`, `TC-029 the changelog entry says that a conflicted update whose suite fails gets one review round, not two`: "neither CHANGELOG.md nor a changelog.d/ fragment holds, as a line of its own: After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two."

Why this change cannot cause it: the sentence is in `CHANGELOG.md` line 14 (the daily release on main moved `changelog.d/225.md` there; this branch only got it from merging main). The check at `tests/merge-update-docs.test.sh:98-99` is `cat CHANGELOG.md changelog.d/*.md | sed ... | grep -qxF` under `set -o pipefail` (line 8). `grep -q` exits on the match at line 14, so `cat`/`sed` die of SIGPIPE, and pipefail makes the pipeline fail even though the line was found. This change touches neither that test, `CHANGELOG.md` nor `changelog.d/225.md`. Suggested fix on main: drop `-q` (send to `/dev/null`) or read the files without a pipe into `grep -q`.

Also: `tests/run.sh` was stopped by the runner's 1-hour background limit after `tests/test-issues.test.sh`, so the files after it did not run here. `tests/changelog-checks.test.sh` passed through TC-032 (all guard cases, TC-022 included); its nested-suite cases were cut off by the same limit.

_Opened by the agent factory. When this issue is closed, the supervisor resumes #216._

Part of #229.

## Comments by trusted authors

### redjhawk at 2026-12-25T18:40:54Z

The output above does not show the failing test. It is TC-029 in `tests/merge-update-docs.test.sh` ("the changelog entry says that a conflicted update whose suite fails gets one review round, not two"); TC-010 of `tests/changelog-checks.test.sh` fails only because its nested suite runs that same test. CI log: https://github.com/redjhawk/customfactory/actions/runs/51781219381

The sentence is in `CHANGELOG.md` (1.5.0). The log shows `sed: couldn't write 436 items to stdout: Broken pipe` just before the failure. The likely cause is the check itself: `cat … | sed … | grep -qxF` under `pipefail`. `grep -q` exits at the first match, now near the top of a long file, `sed` dies writing to the closed pipe, and the pipeline counts as failed.

Suggested fix: do not let the reader close the pipe early (for example `grep -xF … >/dev/null` instead of `grep -q`), keep what the test asserts, and check the similar `cat … | grep -qF` of TC-024 and other tests that read `CHANGELOG.md` the same way. The changelog text needs no change. Leave a `changelog.d/230.md` fragment (patch): v1.5.0 was tagged but its release failed on this test, so a new version is needed.


