# Issue #149 [#148] Accept only a release tag as the ref of a factory update

Part of #148

**Outcome**
A project owner can update the factory to a chosen release, by hand or from the workflow, knowing that the requested ref is only ever treated as a release tag. It can't run commands on the runner or reach `FACTORY_TOKEN`.

**Situation**
`templates/github/workflows/factory-update.yml` (the copy each project installs) writes the `ref` input of a manual run straight into the shell code of its Check step. Its Update step does the same with the repository variables `FACTORY_GIT_NAME`, `FACTORY_GIT_EMAIL` and `FACTORY_UPDATES`. Anyone who can launch the workflow by hand can launch it with any `ref`. Other factory workflows (factory, repair, tickets) already allow only the repository owner. `factory update --ref` accepts any value. Releases are tagged `vX.Y.Z`. This repository's own `.github/workflows/factory-update.yml` gets the fix through the update pull request of the release that contains it.

**Visible behavior**
- The owner launches factory-update with `ref` empty → it checks the latest release, as it does today.
- The owner launches it with `ref` = `v0.8.2` → it checks and updates to that release, as it does today.
- The owner launches it with a malformed `ref` → the run fails at the check with a message naming the value it got and the expected format `vX.Y.Z`. No branch, pull request or issue is created.
- Someone other than the repository owner launches it by hand → the job is skipped and nothing happens.
- The daily scheduled run → unchanged.
- `factory update --ref <malformed>` or `factory update --check --ref <malformed>` in a terminal → exits with an error that gives the expected format. Nothing is downloaded or changed.

**Decision rules**
1. A ref is valid when it is exactly `v`, then three dot-separated groups of digits: `v0.8.2`, `v12.0.10`.
2. An empty ref (manual run without a tag, or no `--ref`) means the latest release.
3. Any other value is rejected. That includes pre-release suffixes, a missing `v`, spaces, quotes and shell metacharacters. The command line and the workflow apply the same rule.
4. Only the repository owner can launch the workflow by hand.
5. No workflow input or repository variable becomes part of the workflow's shell code. All of them reach the script as data.

**Acceptance examples**
- `v0.8.2` → accepted
- empty → the latest release
- `v1.2`, `1.2.3`, `v1.2.3-rc1`, `v1.2.3 ` → rejected with the format message
- `v1.2.3; touch /tmp/pwned`, `$(id)`, `` `id` ``, `v1.2.3' && echo x '` → rejected, and no command runs (no file is created)
- A manual run by an actor who isn't the repository owner → job skipped
- `FACTORY_GIT_NAME` = `O'Brien "x"` → the commit author is exactly that name, and the script is unchanged
- An automated check fails if any `${{ … }}` expression of an input or a variable appears in a `run:` block of factory-update.yml

**Feature path**
1. In a terminal, run `factory update --check --ref 'v1.2.3; touch x'` → error naming the expected format, and no file `x` appears.
2. Run `factory update --check --ref v<current>` → reports the version state, as it does today.
3. In Actions → factory-update → Run workflow, as the owner, with `ref` = `bad tag` → the run fails at Check with the format message, and no update branch, pull request or issue appears.
4. Run it again with an empty `ref` → behaves as the daily run does.

**Documentation**
- `core/docs/UPDATING.md`: manual run is owner-only, and `ref` must be `vX.Y.Z` or empty (also for `factory update --ref`)
- `docs/SECURITY.md`: workflow inputs and variables are passed as data, and manual runs are owner-only
- `CHANGELOG.md`: the change

**Out of scope**
- Letting `FACTORY_TRUSTED_ACTORS` launch workflows by hand (all workflows use the owner rule; change them together later if needed)
- Pre-release tags as update targets
- Reviewing the other workflows for the same pattern (a sibling request if you want one)

**Depends on**
- nothing


## Comments by trusted authors

