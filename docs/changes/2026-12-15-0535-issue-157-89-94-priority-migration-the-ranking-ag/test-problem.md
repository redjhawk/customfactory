# Locked test problem: `tests/run.sh` drops `tests/priority-migration-docs.test.sh`

The blocking findings R2-01 and R2-02 (blocking.md) ask the developer to put
`tests/priority-migration-docs.test.sh` back in the `for t in ...` loop at
`tests/run.sh:19`. The developer cannot make that change:
`tests/run.sh` is a locked file of this change. It is listed in `tests.lock` with hash
`62537ade97dd98a7bb61a08edcdfc22da670abc2a751e053f9f867503bdf3f7d`.

That locked version comes from the TDD red commit `63d5e20`, and that commit is the one
that removed the entry (`git show 63d5e20 -- tests/run.sh`). The previous developer
attempt added the entry back and failed the green gate:
`sha256sum: WARNING: 1 computed checksum did NOT match` /
`locked tests were modified by the implementation`.

The triage of round 2 says `tests/run.sh` "does not match the locked test-file pattern",
but `tests.lock` locks it anyway.

Fix (tests stage): in `tests/run.sh`, add `tests/priority-migration-docs.test.sh` to the
loop after `tests/priority-migration.test.sh`, and lock the new hash. With that in place,
`tests/run.sh` and CI run TC-001 to TC-011 again. No implementation change is needed.
