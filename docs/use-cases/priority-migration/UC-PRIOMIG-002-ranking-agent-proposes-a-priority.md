# UC-PRIOMIG-002: the ranking agent proposes a priority for a request without one

**Covers:** FR-PRIOMIG-005, FR-PRIOMIG-012, FR-PRIOMIG-016

## Actor

Owner (running `factory update`).

## Preconditions

- The project has the factory installed on a version older than the migration release.
- Open owner request #11 has no MoSCoW label and no old priority label; open owner request #10 has `priority:high`.

## Main flow

1. The owner runs `factory update`.
2. The factory runs the ranking agent on #11 (and any other request with no MoSCoW label and none or both old priority labels).
3. The agent proposes `must`, `should` or `could` with a one-line reason; it never proposes `wont`.
4. #11 gets that label and loses any old priority label.
5. The notice lists `#11 should: <reason>`, marked as proposed by the ranking agent.
6. The owner reviews the proposed priorities and changes any they disagree with.

## Alternative and error flows

- **2a. The ranking agent cannot run or fails:** #11 stays without a MoSCoW label and is listed `#11 no priority: the ranking agent failed; label it by hand`; #10 is still migrated and the rest of the migration is done.
- **2b. The agent's answer is not a valid priority:** handled as 2a for that request.

## Postconditions

- Each such request has one of `must`, `should`, `could` and a listed reason, or is listed as `no priority` with why.
- `factory update` exits as it would without the migration.
