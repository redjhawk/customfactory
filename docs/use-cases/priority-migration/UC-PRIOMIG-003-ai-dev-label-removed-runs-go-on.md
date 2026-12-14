# UC-PRIOMIG-003: the `ai-dev` label is removed and runs in progress go on

**Covers:** FR-PRIOMIG-007, FR-PRIOMIG-011, FR-PRIOMIG-012

## Actor

Owner (running `factory update`).

## Preconditions

- The project has the factory installed on a version older than the migration release.
- Issue #42 is at `factory:implement` with `ai-dev`, and its run is queued or running. A closed issue also carries `ai-dev`.

## Main flow

1. The owner runs `factory update`.
2. The factory removes `ai-dev` from #42 and from the closed issue.
3. #42 keeps `factory:implement` and its other labels; its run is not stopped, restarted, launched again or resumed and goes on under the version that runs it.
4. The notice says how many issues `ai-dev` was removed from.

## Alternative and error flows

- **2a. No issue carries `ai-dev`:** nothing changes and the notice says no issue carried it.
- **2b. The removal on one issue is refused:** see UC-PRIOMIG-007.
- **2c. A label of another name was configured as the former `FACTORY_LABEL`:** it is not removed.

## Postconditions

- No issue carries `ai-dev`; the label definition stays in the repository.
- Nothing else on those issues changed.
