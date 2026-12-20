# Questions for the owner

Context: `docs/specifications/priority-migration/functional.md` says under Exclusions "Pull requests: never changed", and FR-PRIOMIG-007 only mentions issues. The shipped migration also removes the `ai-dev` label from open and closed pull requests. Its notice counts them as issues ("ai-dev was removed from N issues"). If it cannot list the pull requests, it adds the line "pull requests failed: they could not be read".

1. Should the priority migration remove the `ai-dev` label from pull requests (open and closed) as well as from issues?
   - **A. Yes, keep what ships.** The exclusion becomes "Pull requests: only the `ai-dev` label is removed; nothing else changes". FR-PRIOMIG-007 covers issues and pull requests. The notice says "ai-dev was removed from N issues and pull requests". A failure to read or edit pull requests is listed as failed, as it is today.
   - **B. No, only issues.** The migration no longer reads or edits pull requests. The exclusion "Pull requests: never changed" stays. `ai-dev` stays on pull requests, where it has no meaning. The pull request part of the code, of TC-006 and of `core/docs/UPDATING.md` is removed.

2. Only if you choose A: should the notice give separate counts for issues and pull requests (for example "ai-dev was removed from 3 issues and 2 pull requests"), or one combined count ("ai-dev was removed from 5 issues and pull requests")?
   - **A. Separate counts.**
   - **B. One combined count.**
