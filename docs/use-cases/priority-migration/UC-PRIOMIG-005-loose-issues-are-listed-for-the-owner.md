# UC-PRIOMIG-005: loose issues are listed for the owner to turn into requests

**Covers:** FR-PRIOMIG-012, FR-PRIOMIG-013

## Actor

Owner (reading the update notice).

## Preconditions

- The project has the factory installed on a version older than the migration release.
- Open issue #30 belongs to no open request, is not a request, is neither `type:technical` nor `base-bug`, and is not labelled `factory-update`.

## Main flow

1. The owner runs `factory update`.
2. The factory leaves #30 as it is: no label, comment, parent or AI request.
3. The notice lists `#30` with its title under the loose issues, with one sentence asking the owner to turn each into a request or the use case of one, since the supervisor ranks loose issues after every request's work.
4. The notice ends with what to review: the proposed priorities, the AI requests opened and the loose issues.
5. The owner prepares a request for #30 (with `/factory-request`).

## Alternative and error flows

- **3a. There is no loose issue:** the list says `none`.

## Postconditions

- Loose issues are unchanged on GitHub and the owner knows each of them.
