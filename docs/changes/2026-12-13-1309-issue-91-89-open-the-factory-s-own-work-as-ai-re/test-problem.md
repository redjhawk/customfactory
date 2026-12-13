# Test problem: TC-020, docs/GLOSSARY.md

Locked test: `tests/ai-requests.test.sh`, `TC-020 docs/GLOSSARY.md defines AI request with its type, priorities, the owner's change and the order`.

It fails:

```
docs/GLOSSARY.md does not say a base bug gets must
docs/GLOSSARY.md does not say a bug gets should
docs/GLOSSARY.md does not say an improvement or documentation gets could
docs/GLOSSARY.md does not say the factory never changes it
docs/GLOSSARY.md does not say a base bug goes first
docs/GLOSSARY.md does not say owner requests go first at the same priority
```

The developer stage cannot write `docs/GLOSSARY.md`: every edit is refused ("File is in a directory that is denied by your permission settings"). The glossary is written by the functional specification stage, which already defined `AI request`, `Factory priority` and `Base bug` there (commit 6cbbd97). So no implementation can make this check pass.

The test asks the glossary for the full rules of `core/docs/WORKFLOW.md` and `docs/OPERATING.md` (each priority, the owner's change, the order), applying `doc_problems` to it as to the two guides. A glossary defines terms; the rules are in the guides, which pass the same check. Either:

- the test checks of the glossary only what a definition holds and what the spec stage wrote: `type:ai-request`, a `- **AI request**:` entry, and that the owner may change its priority (the other `doc_problems` checks stay for `WORKFLOW.md` and `OPERATING.md`); or
- the specification stage adds to the `AI request` entry the priorities (`priority:must` for a base bug, `priority:should` for a bug, `priority:could` for an improvement or documentation), "the factory never changes it", "a base bug goes first" and "at the same priority, the owner's requests go first".

Every other test of this change passes (`tests/ai-requests.test.sh` 40 of 41, `tests/supervisor.test.mjs` 122 of 122, `tests/static.test.sh` with the triage `kind`).
