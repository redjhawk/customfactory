# Test cases: an issue that waits for another issue frees its place (#274)

Test file: `tests/supervisor-waiting-place.test.sh`, in the style of `tests/supervisor-focus-waits.test.sh`: `core/bin/supervisor.mjs` run as a process, one pass per run, against a fake `gh` (fixture of open issues, runs, comments with the stop marker, sub-issues for the request priority, closed state of the issue waited for) that logs every call, and a fake `claude`. "Integration" below means this setup. Documentation cases are file checks in the same file. Expected values are literals written in the case.

Shorthand: "wait stop" = the issue's last stop is `waiting-issue` (or `base-bug`) naming the issue it waits for, no owner comment after it. "Summary" = the supervisor's summary lines. "Calls" = the fake gh call log (launches = `workflow run`, resumes, comments, labels).

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-WAITPLACE-001, FR-WAITPLACE-002, FR-WAITPLACE-003, UC-WAITPLACE-001 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #20 with a `waiting-issue` stop naming open #10, nothing running, #30 ready. When one pass runs. Then the summary has `queue: 0 of 1 in development` before the launch, #20's line contains `free` and `waiting for #10`, and #30 is launched (one launch call, for 30). | Default `MAX_ACTIVE` (1); #20 not launched or commented. |
| TC-002 | FR-WAITPLACE-001, FR-WAITPLACE-002, UC-WAITPLACE-001 | Integration | Given `FACTORY_MAX_ACTIVE=2`, #21 waits for #20 and #20 waits for open #10, nothing else. When a pass runs. Then the queue line reads `queue: 0 of 2 in development`, both lines show `free`, #21's says `waiting for #20`, #20's says `waiting for #10`, and nothing is resumed. | Chain of waits takes no place. |
| TC-003 | FR-WAITPLACE-001, FR-WAITPLACE-002 | Integration | Given `FACTORY_MAX_ACTIVE=2`, a `base-bug` stop on #22 naming open #40, and #23 running. When a pass runs. Then the queue line reads `queue: 1 of 2 in development`, and #22 shows `free` and `waiting for #40`. | `base-bug` stop; mixed with a running issue. |
| TC-004 | FR-WAITPLACE-001, FR-WAITPLACE-007 (failure flow) | Integration | Given a wait stop on #20 naming #10 whose state the fake gh fails to read, `FACTORY_MAX_ACTIVE=1`, #30 ready. When a pass runs. Then #20 shows `free` and `waiting for #10`, is not resumed and not commented, the queue line reads `0 of 1`, and #30 is launched. | Unreadable state is treated as still waiting. |
| TC-005 | FR-WAITPLACE-001 | Integration | Given #20's wait stop is followed by an owner comment. When a pass runs. Then #20 is not treated as waiting: it keeps its place as before this change (counted in the queue line, handled as an owner-comment relaunch). | Owner comment after the stop. |
| TC-006 | FR-WAITPLACE-003, UC-WAITPLACE-001 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #20 waits for open #10 and #30 is held for a reason other than a place (e.g. blocked by an open dependency) and #31 ready. When a pass runs. Then #31 is launched and #30 is not. | Launch only when the candidate is ready. |
| TC-007 | FR-WAITPLACE-001, FR-WAITPLACE-003, UC-WAITPLACE-001 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #20 `waiting-issue` on open #10, #30 running. When a pass runs. Then the queue line reads `queue: 1 of 1 in development` and no launch happens (the place is held by #30, not by #20). | Waiting issue does not hide a real occupant. |
| TC-008 | FR-WAITPLACE-003 | Integration | Given every issue in the factory waits for base bug #40 (never launched, open, ready), `FACTORY_MAX_ACTIVE=1`. When a pass runs. Then #40 is launched (one launch call for 40) and the waiting issues are not. | Base bug goes first, as today. |
| TC-009 | FR-WAITPLACE-004, UC-WAITPLACE-002 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #20 waited for #10 now closed, nothing running. When a pass runs. Then #20 is resumed (one resume of 20) and the queue line counts it: `1 of 1 in development`. | Resumed issue counts in development. |
| TC-010 | FR-WAITPLACE-004, FR-WAITPLACE-007, FR-WAITPLACE-008, UC-WAITPLACE-002 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #10 closed, #20 waited for it, #30 running. When pass 1 runs. Then #20 is not resumed, gets no comment, no label change, its line shows `free`, says it waits for a place and names `#10`, and the queue line reads `1 of 1`. When #30 has ended and pass 2 runs. Then #20 is resumed and no new issue is launched. | Two passes; no comment and no label change in pass 1. |
| TC-011 | FR-WAITPLACE-004 | Integration | Given `FACTORY_MAX_ACTIVE=2`, three issues #20, #21, #22 whose waits ended, one other issue running. When a pass runs. Then exactly one of them (#20, lowest number) is resumed; the other two wait for a place. The number in development never exceeds 2. | More candidates than places. |
| TC-012 | FR-WAITPLACE-004 | Integration | Given `FACTORY_MAX_ACTIVE=2`, #20 waited for closed #10, one issue running, one place free, and an issue waiting for the usage limit. When a pass runs. Then no issue is resumed (no place is free while the usage limit is waited for). | Usage limit holds the place. |
| TC-013 | FR-WAITPLACE-005, UC-WAITPLACE-002 | Integration | Given one free place, #20 whose wait ended and #25 due an update retry. When a pass runs. Then #20 is resumed, #25 is not retried and its line says it waits for a place. | Update retry after ended wait. |
| TC-014 | FR-WAITPLACE-005, UC-WAITPLACE-002 | Integration | Given two free places (`FACTORY_MAX_ACTIVE=2`, none running), #20 whose wait ended, #25 due an update retry, #30 ready new issue. When a pass runs. Then #20 and #25 are launched, in that order, and #30 is not (places exhausted). | Order: ended waits, update retries, new issues. |
| TC-015 | FR-WAITPLACE-005 | Integration | Given one free place, #20 whose wait ended and #30 a ready new issue. When a pass runs. Then #20 is resumed and #30 is not launched. | New issue held while an ended wait is unplaced. |
| TC-016 | FR-WAITPLACE-005 | Integration | Given two free places, #20 and #21 whose waits ended, #25 due an update retry, #30 new. When a pass runs. Then #20 and #21 are resumed and neither #25 nor #30 starts. | Ended waits fill the places first. |
| TC-017 | FR-WAITPLACE-006, UC-WAITPLACE-002 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #20 (request `should`) and #21 (request `must`) waited for closed #10, nothing running. When a pass runs. Then #21 is resumed; #20's line says it waits for a place, names `#10`, #20 gets no comment; no new issue is launched. | Priority beats lower number. |
| TC-018 | FR-WAITPLACE-006 | Integration | Given `FACTORY_MAX_ACTIVE=1`, ended waits #20 (no request), #21 (request `could`), #22 (request `should`), #23 (request `must`), run as four passes with the resumed issue removed from the fixture each time. Then the resume order is 23, 22, 21, 20. | Full priority order, no request last. |
| TC-019 | FR-WAITPLACE-006 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #25 and #24 both with request `should`, waits ended. When a pass runs. Then #24 is resumed. | Lowest number within a priority. |
| TC-020 | FR-WAITPLACE-006 | Integration | Given the request R1 in focus (with an open sub-issue #30) and #20 belonging to another request R2, wait ended, `FACTORY_MAX_ACTIVE=1`. When a pass runs. Then #20 is resumed although its request is not in focus. | Focus does not hold it back. |
| TC-021 | FR-WAITPLACE-007 | Integration | Given an unplaced ended wait #20 with its stage label. When a pass runs. Then the call log has no comment, no `issue edit`, and no label call for #20; its summary line shows `free`. | Nothing written. |
| TC-022 | FR-WAITPLACE-008, UC-WAITPLACE-002 | Integration | Given the state after TC-010 pass 1 repeated for three passes while the place stays taken. Then each pass lists #20 as waiting for a place and still writes nothing; the first pass with a free place resumes it. | Repeated passes, no duplicate comment. |
| TC-023 | FR-WAITPLACE-009, UC-WAITPLACE-003 | Integration | Given `FACTORY_MAX_ACTIVE=0`, #20 and #21 waited for closed #10, #25 due an update retry, #30 ready. When a pass runs. Then both #20 and #21 are resumed; #25 and #30 are not started. | No limit on the number resumed; nothing new. |
| TC-024 | FR-WAITPLACE-009, UC-WAITPLACE-003 | Integration | Given `FACTORY_MAX_ACTIVE=0`, #20 waits for open #10. When a pass runs. Then nothing is resumed, #20 shows `free` and `waiting for #10`. | Still-open wait not resumed with 0. |
| TC-025 | FR-WAITPLACE-009 | Integration | Given `FACTORY_MAX_ACTIVE=0`, five ended waits. When a pass runs. Then all five are resumed. | Many issues. |
| TC-026 | FR-WAITPLACE-010 | Integration | Given #20 resumed after #10 closed, now stopped again with `waiting-issue` naming open #11, `FACTORY_MAX_ACTIVE=1`, #30 ready. When a pass runs. Then #20 shows `free` and `waiting for #11`, the queue line reads `0 of 1`, and #30 is launched. | Stop again after resumption. |
| TC-027 | FR-WAITPLACE-011 | Integration | Given `FACTORY_MAX_ACTIVE=1`, #20 stopped on the usage limit, #21 stopped after an error, #22 with an owner comment after its stop. When a pass runs. Then each is relaunched as before this change and counts in development (queue lines and launch calls equal to the pre-change behaviour pinned by the existing supervisor tests). | Every other relaunch keeps its place. |
| TC-028 | FR-WAITPLACE-011 | Integration | Given `FACTORY_MAX_ACTIVE=1` with one issue running, `factory run <n>` is run by hand for another issue. Then the run starts regardless of the places. | By-hand run ignores places. |
| TC-029 | FR-WAITPLACE-011 | Integration | Given an issue stopped for the owner and `FACTORY_MAX_ACTIVE=1`. When a pass runs. Then it takes no place (`0 of 1`) as before. | Owner stop unchanged. |
| TC-030 | FR-WAITPLACE-012, UC-WAITPLACE-004 | Integration | Given the fixtures of TC-001, TC-010 (pass 1), TC-017 and TC-023. When `factory supervise --dry-run` runs on each. Then the summary lines and queue line equal those of the real pass of the same fixture, and the call log has no `workflow run`, no comment, no `issue edit`, no label write. | Four situations; a dry run on an ended wait with a place free shows it as to be resumed but resumes nothing. |
| TC-031 | FR-WAITPLACE-012, UC-WAITPLACE-004 | Integration | Given `FACTORY_MAX_ACTIVE=2` with the TC-002 chain. When a dry run executes. Then the output shows both waiting issues `free` and `queue: 0 of 2`, with no write call. | Chain in dry run. |
| TC-032 | FR-WAITPLACE-013, UC-WAITPLACE-005 | Unit (file check) | Given `core/docs/WORKFLOW.md`. When the section *Supervisor and repair* is read. Then it contains the three statements: a waiting issue (or base bug) takes no place; it resumes when the issue is closed and a place is free, before update retries and new issues, by request priority then lowest number; with `FACTORY_MAX_ACTIVE=0` every such issue is still resumed and nothing new starts. Checked by distinctive phrases in that section only. | Statements located in the right section. |
| TC-033 | FR-WAITPLACE-014, UC-WAITPLACE-005 | Unit (file check) | Given `docs/OPERATING.md`. Then the `waiting-issue` row, the `base-bug` row and the `FACTORY_MAX_ACTIVE` text each say the waiting issue takes no place and resumes when a place is free, and that `0` still resumes it. | Three places. |
| TC-034 | FR-WAITPLACE-015, UC-WAITPLACE-005 | Unit (file check) | Given `docs/OPERATING.md`. Then the section *Giving it work* has no heading or text "When the queue locks itself", and the other entries of the section remain. | Absence; neighbours intact. |
| TC-035 | FR-WAITPLACE-016, UC-WAITPLACE-005 | Unit (file check) | Given `docs/GITHUB.md`. Then the `FACTORY_MAX_ACTIVE` row says issues that wait for another issue do not count. | Row-scoped check. |
| TC-036 | FR-WAITPLACE-017 | Unit (file check) | Given the header comment of `core/bin/supervisor.mjs` (the comment lines before the first code line). Then the definition of "in development" says an issue that waits for another issue holds no place. | Comment only, not the code. |
| TC-037 | FR-WAITPLACE-018 | Unit (file check) | Given `changelog.d/`. Then one fragment contains exactly the sentence: "An issue that waits for another issue, or for a base bug, no longer takes a place in development, so it cannot stop the queue. It resumes when that issue closes and a place is free, before new work; with `FACTORY_MAX_ACTIVE=0` it still resumes." and follows the fragment format the existing changelog guard accepts. | Exact text; format. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-WAITPLACE-001 | TC-001, TC-002, TC-003, TC-004, TC-005, TC-007 |
| FR-WAITPLACE-002 | TC-001, TC-002, TC-003 |
| FR-WAITPLACE-003 | TC-001, TC-006, TC-007, TC-008 |
| FR-WAITPLACE-004 | TC-009, TC-010, TC-011, TC-012 |
| FR-WAITPLACE-005 | TC-013, TC-014, TC-015, TC-016 |
| FR-WAITPLACE-006 | TC-017, TC-018, TC-019, TC-020 |
| FR-WAITPLACE-007 | TC-010, TC-021 |
| FR-WAITPLACE-008 | TC-010, TC-022 |
| FR-WAITPLACE-009 | TC-023, TC-024, TC-025 |
| FR-WAITPLACE-010 | TC-026 |
| FR-WAITPLACE-011 | TC-027, TC-028, TC-029 |
| FR-WAITPLACE-012 | TC-030, TC-031 |
| FR-WAITPLACE-013 | TC-032 |
| FR-WAITPLACE-014 | TC-033 |
| FR-WAITPLACE-015 | TC-034 |
| FR-WAITPLACE-016 | TC-035 |
| FR-WAITPLACE-017 | TC-036 |
| FR-WAITPLACE-018 | TC-037 |

| Use case | Cases |
|---|---|
| UC-WAITPLACE-001 | TC-001, TC-002, TC-006, TC-007 |
| UC-WAITPLACE-002 | TC-009, TC-010, TC-013, TC-014, TC-017, TC-022 |
| UC-WAITPLACE-003 | TC-023, TC-024 |
| UC-WAITPLACE-004 | TC-030, TC-031 |
| UC-WAITPLACE-005 | TC-032, TC-033, TC-034, TC-035 |
