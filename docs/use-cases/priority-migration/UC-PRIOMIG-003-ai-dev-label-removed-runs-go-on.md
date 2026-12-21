# UC-PRIOMIG-003: the `ai-dev` label is removed and runs in progress go on

**Covers:** FR-PRIOMIG-007, FR-PRIOMIG-011, FR-PRIOMIG-012, FR-PRIOMIG-022

## Actor

Owner (running `factory update`).

## Preconditions

- The project has the factory installed on a version older than the migration release.
- Issue #42 is at `factory:implement` with `ai-dev`, and its run is queued or running. A closed issue #43 also carries `ai-dev`.
- Pull request #44 (merged) and pull request #45 (open) carry `ai-dev`.

## Main flow

1. The owner runs `factory update`.
2. The factory removes `ai-dev` from #42, #43, #44 and #45.
3. #42 keeps `factory:implement` and its other labels; its run is not stopped, restarted, launched again or resumed and goes on under the version that runs it. Nothing else on the other three changed either.
4. The notice gives one combined count: `ai-dev was removed from 4 issues and pull requests`. With `--dry-run` it says `ai-dev would be removed from 4 issues and pull requests`.

## Alternative and error flows

- **2a. No issue or pull request carries `ai-dev`:** nothing changes and the notice says `No issue or pull request carried ai-dev.`
- **2b. The removal on one issue or pull request is refused:** it is listed as failed with its number; the others go on (see UC-PRIOMIG-007).
- **2c. A label of another name was configured as the former `FACTORY_LABEL`:** it is not removed.
- **2d. The pull requests cannot be read:** `ai-dev` is still removed from the issues; the count covers what was handled (for example `ai-dev was removed from 1 issues and pull requests`) and the notice lists `pull requests failed: they could not be read` with the reason. The owner removes `ai-dev` from pull requests by hand.

## Postconditions

- No issue or pull request carries `ai-dev` (except after 2b or 2d); the label definition stays in the repository.
- Nothing else on those issues and pull requests changed.
