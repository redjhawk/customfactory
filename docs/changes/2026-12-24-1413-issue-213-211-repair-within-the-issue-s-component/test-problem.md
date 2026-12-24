# Locked test problem: expected edit rules of the `agent` component are not in sorted order

File: `tests/repair-component.test.sh`.

Failing checks (two, same cause):

- line 190, `TC-001 an agent issue's repair may edit agent's code paths and the shared paths, not server's`:
  `eq ... "$(edits)" "${SHARED}Edit(agent/**) "`
- line 311, `TC-020 the agent issue's repair had agent's permissions`:
  `eq ... "$(edits) $(cmds)" "${SHARED}Edit(agent/**)  Bash(agent-suite:*) "`

`edits()` (line 156) sorts the `Edit(...)` rules (`sort`, with `LC_ALL=C` exported at line 19). `SHARED` is
`Edit(.factory-repair/**) Edit(.factory/local/**) Edit(docs/**) `, so the expected string puts `Edit(agent/**)` after
`Edit(docs/**)`. Sorted, `Edit(agent/**)` always comes before `Edit(docs/**)` ('a' < 'd'), whatever the implementation
gives the agent. The repair gives exactly the expected rules; the test prints:

```
got: Edit(.factory-repair/**) Edit(.factory/local/**) Edit(agent/**) Edit(docs/**)
```

The same pattern works for `server` (line 177) only because `Edit(server/**)` sorts after `Edit(docs/**)`.

Fix: expect the sorted order, for example
`"Edit(.factory-repair/**) Edit(.factory/local/**) Edit(agent/**) Edit(docs/**) "` at line 190 and
`"Edit(.factory-repair/**) Edit(.factory/local/**) Edit(agent/**) Edit(docs/**)  Bash(agent-suite:*) "` at line 311.

Every other check of this file passes with the implementation: 84 passed, 2 failed (these two).
