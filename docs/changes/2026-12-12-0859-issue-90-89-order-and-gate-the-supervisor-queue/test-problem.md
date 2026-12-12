# Test problems (implement, attempt 1)

The implementation is complete: every other unit test of `tests/supervisor.test.mjs` passes, and so do all the integration tests of `tests/supervisor-priority.test.sh` (TC-006, 010, 011, 018, 026, 033 to 036, 041) and TC-040. Two locked tests cannot pass.

## 1. `tests/supervisor.test.mjs:664`: "TC-017 a hold on the first or the last use case leaves the others in order"

```js
assert.deepEqual([tenQueue(1185), tenQueue(1190)],
  [[1181, 1182, 1184, 1186, 1187, 1188, 1189, 1190], [1185, 1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189]]);
```

`tenQueue(held)` puts `factory-hold` on one use case only (`tenOpen`: `n === held`). For `tenQueue(1185)` only #1185 is held, so #1183 is an ordinary candidate. The expected list leaves out #1183, which has no hold, and has 8 items where 9 use cases remain. The second expectation, for `tenQueue(1190)`, keeps #1183 correctly. FR-QUEUEPRIO-006 ("the other use cases of its request remain candidates in their order") requires #1183 to be there.

The implementation returns `[1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189, 1190]` (sub-issue order minus #1185). Fix: the first expected list should be `[1181, 1183, 1182, 1184, 1186, 1187, 1188, 1189, 1190]`.

## 2. `tests/supervisor-priority.test.sh`: TC-038 and TC-039 check `docs/OPERATING.md`, which the implement stage cannot edit

The run context's editable paths are `core/** skills/** templates/** tools/** tests/** evals/** examples/** install.sh CHANGELOG.md README.md` (plus the specifications). `docs/OPERATING.md` is not among them, and the edit was refused. TC-038 fails on its line 13 (`priority:high`/`priority:low`), and TC-039 on its missing priority rules. `core/docs/WORKFLOW.md`, the other half of TC-038 and TC-039, is updated and passes.

The specifications ask for this edit (FR-QUEUEPRIO-018, technical spec "Files to change"), so the problem is where the edit can be made, not the test. Either the edit to `docs/OPERATING.md` is made by a stage or person allowed to write `docs/`, or the tests drop the check on it. The text to use, replacing the line `- **Order** with \`priority:high\` and \`priority:low\`; within them a ranking agent orders by …` (keep its `**Dependencies** …` sentence after it):

```markdown
- **Prioritise requests** with one label each: `priority:must`, `priority:should`, `priority:could` or `priority:wont`. Priority applies only to requests; a `priority:` label on a use case or any other issue is ignored (`priority only applies to requests` in the summary). A request with no priority label launches nothing (`no priority`), `priority:wont` keeps it open and launches nothing (`priority won't`), and two priority labels launch nothing (`conflicting priority labels`). A label change counts at the next supervisor pass; nothing running stops.
- **Order**: must, then should, then could; within a request, its sub-issue list; then a ranking agent (blocking bugs, dependencies, size, age), which never moves a use case across priorities. Base bugs and loose issues come after the use cases. One request is in focus at a time: the highest priority, then the lowest number; a request with a use case in the factory stays in focus until none is left, even when another becomes `priority:must`. **Dependencies** come from …
```

and the line `- **Keep one out** with \`factory-hold\`.` becomes `- **Keep one out** with \`factory-hold\`, for example one use case of a request: the others go on (\`label factory-hold\` in the summary).`
