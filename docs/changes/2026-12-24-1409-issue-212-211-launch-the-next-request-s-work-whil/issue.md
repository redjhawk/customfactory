# Issue #212 [#211] Launch the next request's work while the request in focus only waits for people

Part of #211

**Outcome**
The owner keeps the factory busy while they take time to answer: when every open issue of the request in focus waits for a person, the supervisor launches the next task instead of leaving the queue idle.

**Situation**
Today the request in focus keeps the focus until it has no issue left in the factory, and an issue stopped for the owner still counts (WORKFLOW.md, *One request at a time*). Its place is freed (`0 of 1 in development`), but use cases of every other request show `request #N comes first`, so nothing is launched. `FACTORY_QUEUE_BY_REQUEST=off` is the only way out, and it drops the focus also while the request is progressing. The priority gate, the blockers, `factory-hold` and the base-bug rules stay as they are.

**Visible behavior**
- The request in focus has a ready use case → the supervisor launches it, as today.
- The request in focus has no ready use case, and each of its open issues in the factory waits for a person (questions, needs-human, given up, one-way door…) or is blocked by one that does → the supervisor launches the first candidate of the next request in priority order (must > should > could, then the existing tie-breaks).
- The summary says why the focus moved: `request #118 waits for the owner (#196, #193, #134); next: request #122`.
- When the owner answers and the original request has a ready use case again → it goes first again on the next launch; the request started meanwhile is not finished first.
- A request with an issue that is running, or waiting for a relaunch the factory makes on its own (usage limit, retry, repair, base bug) → it keeps the focus, as today.

**Decision rules**
1. An issue "waits for a person" when its last stop is one the supervisor does not resume without the owner (the `none(..., false)` cases: questions, needs-human, give-up, sensitive files…).
2. The focus moves only when the request in focus has no ready candidate and none of its issues in the factory will go on without the owner.
3. Among the requests that have a candidate, the next one is chosen with the existing focus order (priority, owner before AI request, lowest number).
4. The request that waited regains the focus as soon as it has a ready candidate or an issue that goes on without the owner.
5. `FACTORY_MAX_ACTIVE` still caps the issues in development; an issue that waits for a person never counts.
6. `FACTORY_QUEUE_BY_REQUEST=off` keeps its meaning: no focus at all.

**Acceptance examples**
- Request #118 (must) has #196 with questions, #193 and #134 given up, nothing else ready; request #122 (must) has ready #145 → #145 is launched; summary names #118 as waiting for the owner.
- Same, but #118 also has ready #150 → #150 is launched; #145 shows `request #118 comes first`.
- #145 of #122 is running; the owner answers #196 and it is resumed → #196 runs; the next free place goes to #118's ready use case before #122's next one.
- Request #118 has only #129 running → #145 stays held (`request #118 comes first`).
- `FACTORY_QUEUE_BY_REQUEST=off` → order by priority only, as today.

**Feature path**
1. In a repository with two `priority:must` requests, stop every open use case of the first one for the owner (questions or needs-human).
2. Run `factory supervise --dry-run` → it plans to launch the second request's first ready use case and says the first request waits for the owner.
3. Answer one of the first request's issues and run the supervisor again → that issue is resumed, and the first request's use cases go before the second's for the next free place.

**Out of scope**
- Running more than `FACTORY_MAX_ACTIVE` issues at a time.
- Changing priorities or the order inside a request.

**Documentation**
- `core/docs/WORKFLOW.md`, *One request at a time*: say that the focus passes to the next request while every open issue of the request in focus waits for a person, and comes back as soon as it has work again; update the summary examples.
- The header comment of `core/bin/supervisor.mjs` that describes the focus.
- A `changelog.d/` fragment: "The queue no longer stands still while the request in focus only waits for the owner: the supervisor launches the next request's work, and the first request takes the focus back once it has work again."

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-25T18:40:15Z

**A.** The existing focus order decides (priority, then owner before AI request, then lowest number). The request that waited takes the focus back only when it ranks first anyway; at the same rank the lowest number wins as today. Nothing is remembered between passes. Rule 4 and the third visible behaviour should say this instead of "the request that waited always goes first".

### redjhawk at 2026-12-25T18:40:58Z

1. **A**, the existing focus order: priority, then owner before AI request, then lowest number. Nothing is remembered between passes.

### redjhawk at 2026-12-27T21:57:42Z

Continue. The answers above stand: A, the existing focus order.

### redjhawk at 2026-12-27T21:59:25Z

The factory is now v1.6.0. Merge `main` again and continue; the answers above stand: A, the existing focus order.

### redjhawk at 2026-12-27T22:02:47Z

`main` is merged into the branch by hand: both sides had only added tests to `tests/supervisor.test.mjs`, all are kept and the lock is recomputed. Continue with the implementation; the answers above stand: A, the existing focus order.

