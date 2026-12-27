# Questions for the owner

FR-CHECKS-023 to -026 are written (invalid values fall back to the defaults, the five-minute bound holds for every value, documentation). Two choices are still yours:

1. **Fewer than three attempts.** FR-CHECKS-015 asks for at least three attempts, but `FACTORY_LOG_ATTEMPTS` can be set to 1, 2, 0 or a negative number today (the technical specification of #180 even describes `FACTORY_LOG_ATTEMPTS=1` as "the behaviour of before"). What should the factory do with a whole number below 3?
   - a) Allow 1 and 2 (the project opts out of retries on purpose); treat 0 and negative values as invalid, so they fall back to the default 4. FR-CHECKS-015 then applies to the default only.
   - b) Raise any value below 3 to 3 (FR-CHECKS-015 holds for every setting).
   - c) Treat any value below 3 as invalid and use the default 4.

2. **When the next pause would pass the five-minute budget.** For example with `FACTORY_LOG_PAUSE=60` the pauses would be 60, 120, 240: the third would bring the total to 420 s. What happens at that point?
   - a) Stop trying: the attempt just made is the last one, and the check is reported with its fetch error (fewer attempts than configured).
   - b) Shorten that pause to what is left of the 300 s (here 120 s), make the attempt, then stop pausing and trying once the budget is used up.
   - c) Something else (please say).
