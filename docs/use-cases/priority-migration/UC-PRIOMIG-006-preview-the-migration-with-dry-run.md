# UC-PRIOMIG-006: preview the migration with `--dry-run`

**Covers:** FR-PRIOMIG-014

## Actor

Owner.

## Preconditions

- The project has the factory installed on a version older than the migration release, with requests, old priority labels, `ai-dev` labels and factory work outside a request, as in UC-PRIOMIG-001 to 005.

## Main flow

1. The owner runs `factory update --dry-run`.
2. The factory changes nothing on GitHub (no label added or removed, no issue opened or linked) and does not run the ranking agent.
3. It prints the migration section as it would be: `#10 must: was priority:high`, `#11 priority to be proposed by the ranking agent`, `ai-request (could) for #76` without a number, the loose issues, and the `ai-dev` count.
4. The owner decides whether to run the real update.

## Alternative and error flows

- **2a. GitHub cannot be read:** the section says the migration could not be previewed and why (UC-PRIOMIG-007).

## Postconditions

- Nothing changed on GitHub and no agent ran.
