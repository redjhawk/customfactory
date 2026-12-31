# UC-AWAITED-008: Preview the awaited issues with `--dry-run`

**Covers:** FR-AWAITED-009, FR-AWAITED-015

## Actor

Owner.

## Preconditions

- The setting of UC-AWAITED-001, with a free place.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The queue line shows #242 before #230.
3. The decisions and `not launched` lines are the ones a real pass would print, including `; #228, #229 wait for it` for a held awaited issue.
4. Nothing is launched, labelled or commented on GitHub.

## Alternative and error flows

- **2a. #242 held:** the line of #242 reads `label factory-hold; #228, #229 wait for it`, as in a real pass.

## Postconditions

- The owner can check the order before letting the supervisor run.
