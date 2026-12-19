# UC-PRIOMIG-011: an earlier AI request is recognised even when its later edits failed

**Covers:** FR-PRIOMIG-009, FR-PRIOMIG-012, FR-PRIOMIG-021

## Actor

Owner (running `factory update`), or the `factory-update` workflow refreshing its pull request.

## Preconditions

- The installed version is older than the migration release.
- A first run opened AI request #140 for open `type:technical` issue #76, which belongs to no open request. Both the edit adding `Work: #76` to the body of #140 and the link of #76 as its sub-issue failed, so #76 still belongs to no open request.
- Open `type:technical` issue #7 and open `type:technical` issue #760 also belong to no open request. Neither has an AI request.

## Main flow

1. The actor runs the update again.
2. The factory finds that open AI request #140 was opened by the migration for #76, from the body #140 was opened with.
3. It opens no AI request for #76 and changes neither #76 nor #140.
4. The factory opens one AI request for #7 and one for #760, each its own work, because #140 is not the AI request of #7 or #760.
5. The notice lists `ai-request #140 (could) already holds #76` and the AI requests opened for #7 and #760.

## Alternative and error flows

- **2a. Only the body edit failed, or only the sub-issue link:** the same; #140 is recognised and nothing is opened.
- **2b. #140 is closed:** it is not recognised; #76 gets a new AI request like any issue outside an open request.
- **2c. The update runs a third time:** the same result as the second run.

## Postconditions

- #76 has exactly one AI request, #140.
- An AI request opened for one issue is never taken for the AI request of another issue whose number shares digits with it.
