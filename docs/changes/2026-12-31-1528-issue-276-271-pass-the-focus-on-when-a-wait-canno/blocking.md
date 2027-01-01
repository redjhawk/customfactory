# Failed checks of PR #294

The project's own CI fails on this change. Fix the cause in the code (or in the change folder, for a file the factory wrote):

### evals

https://github.com/redjhawk/customfactory/actions/runs/53055435783/job/164287542538

```
Finished uploading artifact content to blob storage!
SHA256 digest of uploaded artifact is f408c2c335a0db554d884e02a7444fb2fb35901a3e3098a71b878e5e648848bb
Finalizing artifact upload
Artifact eval-results successfully finalized. Artifact ID 18367640887
Artifact eval-results has been successfully uploaded! Final size is 34951486 bytes. Artifact ID is 18367640887
Artifact download URL: https://github.com/redjhawk/customfactory/actions/runs/53055435783/artifacts/18367640887
Post job cleanup.
[command]/usr/bin/git version
git version 2.56.1
Copying '/home/runner/.gitconfig' to '/home/runner/work/_temp/3eb19d12-b4de-42cf-8f56-f338c4678f03/.gitconfig'
Temporarily overriding HOME='/home/runner/work/_temp/3eb19d12-b4de-42cf-8f56-f338c4678f03' before making global git config changes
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
/home/runner/work/_temp/git-credentials-48beb670-b048-4904-b1fb-e05d765a1312.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git.path \/home\/runner\/work\/_temp\/git\-credentials\-48beb670\-b048\-4904\-b1fb\-e05d765a1312\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path
/home/runner/work/_temp/git-credentials-48beb670-b048-4904-b1fb-e05d765a1312.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path \/home\/runner\/work\/_temp\/git\-credentials\-48beb670\-b048\-4904\-b1fb\-e05d765a1312\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git.path
/github/runner_temp/git-credentials-48beb670-b048-4904-b1fb-e05d765a1312.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git.path \/github\/runner_temp\/git\-credentials\-48beb670\-b048\-4904\-b1fb\-e05d765a1312\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git/worktrees/*.path
/github/runner_temp/git-credentials-48beb670-b048-4904-b1fb-e05d765a1312.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git/worktrees/*.path \/github\/runner_temp\/git\-credentials\-48beb670\-b048\-4904\-b1fb\-e05d765a1312\.config
[command]/usr/bin/git submodule foreach --recursive git config --local --show-origin --name-only --get-regexp remote.origin.url
Removing credentials config '/home/runner/work/_temp/git-credentials-48beb670-b048-4904-b1fb-e05d765a1312.config'
Cleaning up orphan processes
```

### test

https://github.com/redjhawk/customfactory/actions/runs/53055430898/job/164287527498

```
# pass 309
# fail 0
# cancelled 0
# skipped 0
# todo 0
# duration_ms 6294.07488
##[error]Process completed with exit code 1.
Post job cleanup.
[command]/usr/bin/git version
git version 2.56.1
Temporarily overriding HOME='/home/runner/work/_temp/8e4f73d7-0f36-403f-a015-907b1a776029' before making global git config changes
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
/home/runner/work/_temp/git-credentials-902df0ee-b7da-4600-9c13-f6a7ba4f01ec.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git.path \/home\/runner\/work\/_temp\/git\-credentials\-902df0ee\-b7da\-4600\-9c13\-f6a7ba4f01ec\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path
/home/runner/work/_temp/git-credentials-902df0ee-b7da-4600-9c13-f6a7ba4f01ec.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path \/home\/runner\/work\/_temp\/git\-credentials\-902df0ee\-b7da\-4600\-9c13\-f6a7ba4f01ec\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git.path
/github/runner_temp/git-credentials-902df0ee-b7da-4600-9c13-f6a7ba4f01ec.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git.path \/github\/runner_temp\/git\-credentials\-902df0ee\-b7da\-4600\-9c13\-f6a7ba4f01ec\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git/worktrees/*.path
/github/runner_temp/git-credentials-902df0ee-b7da-4600-9c13-f6a7ba4f01ec.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git/worktrees/*.path \/github\/runner_temp\/git\-credentials\-902df0ee\-b7da\-4600\-9c13\-f6a7ba4f01ec\.config
[command]/usr/bin/git submodule foreach --recursive git config --local --show-origin --name-only --get-regexp remote.origin.url
Removing credentials config '/home/runner/work/_temp/git-credentials-902df0ee-b7da-4600-9c13-f6a7ba4f01ec.config'
Cleaning up orphan processes
```
