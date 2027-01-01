# UC-OWNERWAIT-004: The owner removes the cause and the wait goes on

**Covers:** FR-OWNERWAIT-010

## Actor

Owner.

## Preconditions

- The summary has `#228 waits for #242: label factory-hold` and request #140 waits for the owner; the focus is on request #150.

## Main flow

1. The owner removes `factory-hold` from #242 (or gives its request a priority, or breaks the circular wait by removing a wait).
2. At the next pass, #242 is no longer held: the wait of #228 goes on and its cause line is gone.
3. #140 takes part in the choice of the focus again by the usual order (priority, then request number). Having waited gives it no precedence.
4. With a free place, #242 is launched as the awaited issue (FR-AWAITED).

## Alternative and error flows

- **3a. #150 ranks before #140:** #150 keeps the focus.
- **4a. No place is free:** #242 is launched when one frees up; the cause line is gone all the same.

## Postconditions

- Nothing was commented or labelled by the factory.
