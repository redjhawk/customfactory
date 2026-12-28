# Suite failure after updating from main

```
✔ #212 TC-013 one issue that goes on is enough: with #196 asking questions and #129 running, #118 keeps the focus (0.073701ms)
✔ #212 TC-014 an issue waiting for a base bug that gave up waits for a person: #118 waits for people and #145 is launched (0.125239ms)
✔ #212 TC-015 an issue whose state cannot be read goes on: its request keeps the focus and nothing of #122 is launched (0.086992ms)
✔ #212 TC-016 once #196 is resumed and #118 has ready #150, #118 ranks first (lower number) and #150 goes before #146 (0.076706ms)
✔ #212 TC-016 in the other numbering, the request that waited (#130) does not take the focus from #122 (0.074733ms)
✔ #212 TC-017 a could request that waited does not take the focus back from a must request: #146 goes, #150 waits (0.05945ms)
✔ #212 TC-017 with #196 resumed but no candidate in the could request #118, the must request #122 keeps the focus (0.041813ms)
✔ #212 TC-018 a request that waited and now has a ready use case gets no precedence: #122, the lower number, launches #146 (0.046651ms)
✔ #212 TC-018 at the same priority an owner request keeps the focus against an AI request that waited (0.075243ms)
✔ #212 TC-021 one summary line per request that waits for people, its issues highest number first, naming the request in focus (0.178389ms)
✔ #212 TC-021 an issue that waits through a chain is listed once, with the other issues of its request (0.111578ms)
✔ #212 TC-021 a request with a single waiting issue lists it alone (0.064347ms)
✔ #212 TC-024 when the other request's use cases are all held, the line ends "next: none" (0.069845ms)
✔ #212 TC-024 when the other request is priority:wont, the line ends "next: none" (0.059259ms)
✔ #212 TC-027 with FACTORY_QUEUE_BY_REQUEST=off there is no focus, no request that waits, and the order is by priority only (0.063195ms)
✔ #212 TC-032 a could request with an issue that goes on keeps the focus against a must request with a candidate (0.043125ms)
✔ #212 TC-032 of two requests with an issue that goes on, the higher priority is in focus (0.044517ms)
✔ #212 TC-032 a request whose issues only wait for people is left out: the must request with a candidate takes the focus (0.038458ms)
✔ #182 TC-007 descendants closed as completed are finished (0.057937ms)
✔ #182 TC-007 descendants closed as not planned are finished (0.024187ms)
✔ #182 TC-007 descendants with one open are not finished, and no descendant is not finished (0.029244ms)
✔ #182 TC-011 work spread over two releases gives the release that contains all of it (0.094272ms)
✔ #182 TC-011 the earliest release by publication time wins, not by tag name (0.028944ms)
✔ #182 TC-011 no pull request at all gives no version and no wait (0.033881ms)
✔ #182 TC-011 work in no published release waits for a release (0.025408ms)
✔ #182 TC-021 the latest closing comment counts only from a trusted author: it lists #11 and #12 (0.294044ms)
✔ #182 TC-021 a reopened request whose descendants are all listed in its closing comment has no new descendant (0.175576ms)
✔ #182 TC-021 a reopened request with a descendant missing from its closing comment is closed again (0.103406ms)
✔ #182 TC-018 a reopened request with no new descendant is skipped, not waiting, even while its work waits for a release (0.070106ms)
✔ #232 TC-001 an issue with a run in progress and a newer run cancelled with 0 steps reads "a run is queued or in progress" (166.156037ms)
✔ #232 TC-001 that issue gets no launch, relaunch, repair, label or give-up call (174.428552ms)
✔ #232 TC-002 a queued or waiting run with a newer failed run reads "a run is queued or in progress" and nothing is done (278.6674ms)
✔ #232 TC-003 a success followed by a run cancelled with an empty steps list reads "last run success, no stop" (192.576719ms)
✔ #232 TC-004 a run cancelled with no job at all, alone, is handled as an issue with no run (183.285098ms)
✔ #232 TC-005 a success followed by two runs cancelled with 0 steps reads "last run success, no stop" (224.064274ms)
✔ #232 TC-006 of an older failure and a newer success, the decision is made on the success (162.179232ms)
✔ #232 TC-007 a run cancelled after 5 of 7 steps and 12 minutes, limit 240, waits for the owner, free, not relaunched (208.164938ms)
✔ #232 TC-008 a run whose job ran exactly its 240-minute limit is relaunched like a crash (221.287621ms)
✔ #232 TC-009 a run cancelled by hand after steps, then an error stop marker, gets the stop marker's retry (228.413442ms)
✔ #232 TC-010 an owner comment whose only run was cancelled with 0 steps is relaunched once, "the owner comment started no run" (198.878117ms)
✔ #232 TC-010 once that relaunch shows as a new queued run, the next pass relaunches nothing (358.516651ms)
✔ #232 TC-010 before the wait has elapsed, the owner comment is not relaunched yet (164.343416ms)
✔ #232 TC-011 with FACTORY_MAX_ACTIVE=2 and two issues running, one with a newer run cancelled with 0 steps, nothing is launched (199.411622ms)
✔ #232 TC-012 with FACTORY_MAX_ACTIVE=2, one busy issue and one ready issue, exactly that issue is launched (279.371461ms)
✔ #232 TC-013 a cancelled run whose jobs request fails counts as run: the pass ends and reads "cancelled by hand" (222.394873ms)
✔ #232 TC-013 a cancelled run whose answer has no steps field, or no jobs field, counts as run (434.686152ms)
✔ #232 TC-014 factory supervise --dry-run on the TC-001 runs prints "a run is queued or in progress" and the lines of a real pass, and writes nothing (316.249287ms)
✔ #232 TC-014 factory supervise --dry-run on the TC-003 runs prints "last run success, no stop" and the lines of a real pass, and writes nothing (358.997218ms)
✔ #232 TC-014 factory supervise --dry-run on the TC-010 runs prints "the owner comment started no run" and the lines of a real pass, and writes nothing (338.462098ms)
✔ #232 TC-014 factory supervise --dry-run on the TC-011 runs prints "a run is queued or in progress" and the lines of a real pass, and writes nothing (373.463985ms)
✔ #232 TC-014 factory supervise --dry-run on the TC-011 runs prints "queue: 2 of 2 in development" (170.957666ms)
✔ #232 TC-017 a run cancelled while queued (a job, 0 steps), alone, is handled as no run, never "cancelled by hand" (187.403046ms)
ℹ tests 227
ℹ suites 0
ℹ pass 227
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 5901.447604
```
