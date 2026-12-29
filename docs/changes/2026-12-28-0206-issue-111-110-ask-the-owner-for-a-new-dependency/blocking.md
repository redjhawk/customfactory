# Failed checks of PR #248

The project's own CI fails on this change. Fix the cause in the code (or in the change folder, for a file the factory wrote):

### evals

https://github.com/redjhawk/customfactory/actions/runs/52602678511/job/162772342877

```
Finished uploading artifact content to blob storage!
SHA256 digest of uploaded artifact is d223c5e2e06027418b6c06b930f2887b41cc1f8957736b177a52064f157df3d7
Finalizing artifact upload
Artifact eval-results successfully finalized. Artifact ID 18177564694
Artifact eval-results has been successfully uploaded! Final size is 43757078 bytes. Artifact ID is 18177564694
Artifact download URL: https://github.com/redjhawk/customfactory/actions/runs/52602678511/artifacts/18177564694
Post job cleanup.
[command]/usr/bin/git version
git version 2.56.1
Copying '/home/runner/.gitconfig' to '/home/runner/work/_temp/d3edd352-bc60-4bc7-9ed8-2086ed68c757/.gitconfig'
Temporarily overriding HOME='/home/runner/work/_temp/d3edd352-bc60-4bc7-9ed8-2086ed68c757' before making global git config changes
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
/home/runner/work/_temp/git-credentials-ad180df0-1b08-478a-bef2-076952fdc335.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git.path \/home\/runner\/work\/_temp\/git\-credentials\-ad180df0\-1b08\-478a\-bef2\-076952fdc335\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path
/home/runner/work/_temp/git-credentials-ad180df0-1b08-478a-bef2-076952fdc335.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/home/runner/work/customfactory/customfactory/.git/worktrees/*.path \/home\/runner\/work\/_temp\/git\-credentials\-ad180df0\-1b08\-478a\-bef2\-076952fdc335\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git.path
/github/runner_temp/git-credentials-ad180df0-1b08-478a-bef2-076952fdc335.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git.path \/github\/runner_temp\/git\-credentials\-ad180df0\-1b08\-478a\-bef2\-076952fdc335\.config
[command]/usr/bin/git config --local --get-all includeif.gitdir:/github/workspace/.git/worktrees/*.path
/github/runner_temp/git-credentials-ad180df0-1b08-478a-bef2-076952fdc335.config
[command]/usr/bin/git config --local --unset includeif.gitdir:/github/workspace/.git/worktrees/*.path \/github\/runner_temp\/git\-credentials\-ad180df0\-1b08\-478a\-bef2\-076952fdc335\.config
[command]/usr/bin/git submodule foreach --recursive git config --local --show-origin --name-only --get-regexp remote.origin.url
Removing credentials config '/home/runner/work/_temp/git-credentials-ad180df0-1b08-478a-bef2-076952fdc335.config'
Cleaning up orphan processes
```
