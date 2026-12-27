# UC-SUPERSEDE-004 Learn the supersede rules from the documentation

**Covers:** FR-SUPERSEDE-010

## Actor

Owner.

## Preconditions

- The owner has an old update pull request open and wonders what a new release does to it.

## Main flow

1. The owner opens `core/docs/UPDATING.md`, section *Update through a pull request*.
2. It says that when the update opens a newer release's pull request it closes the older update pull requests that hold only its commit, with their notices and a "Superseded by" comment, keeps open those with the owner's commits and names them in the new notice, and never deletes branches.
3. The header comment of `templates/github/workflows/factory-update.yml` says the same in one sentence.
4. The release's changelog fragment tells the owner: "The factory-update workflow closes the outdated update pull requests and their notices when it opens a newer release's, unless they hold your changes."

## Alternative and error flows

- **A1, none:** the section is the only place the owner must read; no other page is needed to learn the rule.

## Postconditions

- The owner knows what is closed, what stays open and why, and that branches are kept.
