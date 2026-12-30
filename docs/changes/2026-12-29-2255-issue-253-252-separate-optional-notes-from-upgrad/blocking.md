# Failed checks of PR #265

The project's own CI fails on this change. Fix the cause in the code (or in the change folder, for a file the factory wrote):

### test

https://github.com/redjhawk/customfactory/actions/runs/52656602127/job/162954449117

```
# pass 243
# fail 0
# cancelled 0
# skipped 0
# todo 0
# duration_ms 7625.751234
##[error]Process completed with exit code 1.
Post job cleanup.
[command]/usr/bin/git version
git version 2.56.1
Temporarily overriding HOME='/home/runner/work/_temp/da5a38b3-0fe6-4eff-ba55-9f9a5e4c9e5d' before making global git config changes
Adding repository directory to the temporary git global config as a safe directory
[command]/usr/bin/git config --global --add safe.directory /home/runner/work/customfactory/customfactory
Removing SSH command configuration
[command]/usr/bin/git config --local --name-only --get-regexp core\.sshCommand
[command]/usr/bin/git submodule foreach --recursive sh -c "git config --local --name-only --get-regexp 'core\.sshCommand' && git config --local --unset-all 'core.sshCommand' || :"
Removing HTTP extra header
[command]/usr/bin/git config --local --name-only --get-regexp http\.https\:\/\/github\.com\/\.extraheader
[command]/usr/bin/git submodule foreach --recursive sh -c "git config --local --name-only --get-regexp 'http\.https\:\/\/github\.com\/\.extraheader' && git config --local --unset-all 'http.https://github.com/.extraheader' || :"
Removing includeIf entries pointing to credentials config files
[command]/usr/bin/git config --local --name-only --get-regexp ^includeIf\.gitdir:
includeif.gitdir:/home/runner/work/customfactory/customfactory/.git.path
includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path
includeif.gitdir:/github/workspace/.git.path
includeif.gitdir:/github/workspace/.git/worktrees/*.path
[command]/usr/bin/git config --local --get-all includeif.gitdir:/home/runner/work/customfactory/customfactory/.git.path
/home/runner/work/_temp/git-credentials-a5ca8441-fa44-4c4b-9237-827cf93b891b.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git.path \/home\/runner\/work\/_temp\/git\-credentials\-a5ca8441\-fa44\-4c4b\-9237\-827cf93b891b\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path
/home/runner/work/_temp/git-credentials-a5ca8441-fa44-4c4b-9237-827cf93b891b.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path \/home\/runner\/work\/_temp\/git\-credentials\-a5ca8441\-fa44\-4c4b\-9237\-827cf93b891b\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git.path
/github/runner_temp/git-credentials-a5ca8441-fa44-4c4b-9237-827cf93b891b.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git.path \/github\/runner_temp\/git\-credentials\-a5ca8441\-fa44\-4c4b\-9237\-827cf93b891b\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git/worktrees/*.path
/github/runner_temp/git-credentials-a5ca8441-fa44-4c4b-9237-827cf93b891b.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git/worktrees/*.path \/github\/runner_temp\/git\-credentials\-a5ca8441\-fa44\-4c4b\-9237\-827cf93b891b\.config
[command]/usr/bin/git submodule foreach --recursive git config --local --show-origin --name-only --get-regexp remote.origin.url
Removing credentials config '/home/runner/work/_temp/git-credentials-a5ca8441-fa44-4c4b-9237-827cf93b891b.config'
Cleaning up orphan processes
```
