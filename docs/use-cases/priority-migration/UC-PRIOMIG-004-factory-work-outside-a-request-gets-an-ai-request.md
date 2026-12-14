# UC-PRIOMIG-004: factory work outside a request gets an AI request

**Covers:** FR-PRIOMIG-006, FR-PRIOMIG-008, FR-PRIOMIG-009, FR-PRIOMIG-010, FR-PRIOMIG-012

## Actor

Owner (running `factory update`).

## Preconditions

- The project has the factory installed on a version older than the migration release.
- Open `type:technical` issue #76 is a follow-up of closed loose bug #67 and belongs to no open request. Open `base-bug` issue #133 belongs to no open request.
- Open technical task #80 is the work of a use case of open request #89.
- The labels `type:ai-request` and the MoSCoW labels may be missing.

## Main flow

1. The owner runs `factory update`.
2. The factory creates the labels `type:ai-request` and the four MoSCoW labels that are missing, and leaves existing ones unchanged.
3. For #76 it opens an AI request titled as #76, labelled `type:ai-request` and `priority:could`, and makes #76 its sub-issue. The body says the factory opened it when migrating, names #76 and its former parent #67, gives the priority with its rule, and says the owner may change it.
4. For #133 it opens an AI request labelled `priority:must` (base bug) with #133 as its sub-issue; #133 gets `type:technical`.
5. #80 is not changed and gets no AI request.
6. The notice lists `ai-request #140 (could) holds #76` and the one for #133.
7. The owner reviews the AI requests and changes a priority label if they want.

## Alternative and error flows

- **1a. The update runs again:** no second AI request is opened for #76 or #133 and nothing they were given changes; they now belong to an open request.
- **3a. The AI request is opened but #76 cannot be linked as its sub-issue:** it is listed as failed; the AI request's body still names #76. See UC-PRIOMIG-007.
- **3b. The owner removed the priority label of an AI request opened earlier:** it stays without one.

## Postconditions

- Every open `type:technical` or `base-bug` issue is the work of an open request, and no issue has more than one AI request.
