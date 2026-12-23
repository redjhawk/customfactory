# UC-TESTISSUE-003: Learn how to get a fresh issue from the documentation

**Covers:** FR-TESTISSUE-010, FR-TESTISSUE-011

## Actor

Factory contributor who is about to write a test of the factory.

## Preconditions

- The contributor has the factory repository and has not yet read the test helpers.

## Main flow

1. The contributor opens the README section on the factory's tests.
2. They read how a test gets a fresh issue from the test helpers.
3. They read that a hand-picked issue number fails the offline tests.
4. They write their test with a fresh issue and the offline tests pass.
5. They open `CHANGELOG.md` and find the entry for this change.

## Alternative and error flows

- **4a. The contributor skips the README and picks a number:** the offline tests fail and say how to get a fresh issue (UC-TESTISSUE-002).

## Postconditions

- The contributor knows how to get a fresh issue without reading the helpers' code.
- `CHANGELOG.md` records the change.
