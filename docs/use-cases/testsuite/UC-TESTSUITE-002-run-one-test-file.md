# UC-TESTSUITE-002: Run one throw-away-repository test file on its own

## Actor

Developer, or factory stage verifying a change.

## Preconditions

- The repository is checked out.
- `FACTORY_HOME` may be set in the calling environment to another factory's folder.

## Main flow

1. The actor runs `bash tests/<name>.test.sh` for `static`, `gates`, `e2e` or `components`.
2. The file builds its throw-away repository with its own `.factory/config.sh`.
3. Every factory command it runs there loads that configuration, not the one of `FACTORY_HOME`.
4. The file reports the same results as with `FACTORY_HOME` unset, and exits 0 when all cases pass.

## Alternative and error flows

- E1. A case fails for a real defect: the output names the case and the file exits non-zero.

## Postconditions

- Results do not depend on `FACTORY_HOME` in the calling environment.

## Covers

FR-TESTSUITE-003
