# Blocking review findings (round 1)

## R1-01 [spec] `templates/github/workflows/factory-update.yml:135`

FR-SUPERSEDE-004: each closed pull request and notice gets, before closing, one comment `Superseded by the update to <new tag>: #<new PR>, #<new notice>`. Problem: on a newly created pull request, `pr` comes from `gh pr list --head "$branch" --state open` right after `gh pr create`. GitHub's list can lag behind the create, so `pr` can be empty. The loop still runs and then posts `Superseded by the update to v1.3.4: #, #51` and closes the old pull request and its notice, with no link to the pull request that replaces them. Closed is hard to undo here, because the owner then has to find the new pull request by hand. This is low severity, since `pr` was already obtained this way before this change. Suggested fix: take the number from the URL that `gh pr create` prints (`grep -oE '[0-9]+$'`, as the notice already does with `gh issue create`), or guard the close loop with `[ -n "$pr" ] && [ -n "$issue" ]` and skip closing with a `::warning::`. Closing is then skipped, never done with a comment that names nothing.

Triage: factory-update.yml:129-135: after `gh pr create`, `pr` is re-read with `gh pr list --head` and nothing checks it before the close loop. If it is empty, outdated pull requests and notices are closed with the comment `Superseded by the update to <tag>: #, #<issue>`. That breaks rule 4 (the comment must name the new pull request), and a close is hard to undo. Before this change an empty `pr` only skipped the auto-merge.

