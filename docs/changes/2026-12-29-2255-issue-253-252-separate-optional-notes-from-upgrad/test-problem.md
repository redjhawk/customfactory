# Test problem: TC-019 in tests/upgrade-notes-docs.test.sh fails in CI's shallow checkout

The CI failure of PR #265 (`test` job, see blocking.md) comes from a locked test, not from the implementation. Locally,
where the clone has full history, every test file this change touches passes: `tests/upgrade-notes-docs.test.sh` (4
passed), release (21), install (93), update-supersede (39). So do static, update-ref, changelog-checks, the changelog
guard, shellcheck and the node tests (243 passed in CI as well). The code CI tested is the same code.

## The faulty check

`tests/upgrade-notes-docs.test.sh`, lines 108-110 (TC-019):

```bash
touched=$(git log -E --grep='#253([^0-9]|$)' --format='%h %s' -- .factory/local/prompts/implement.md \
  .factory/local/prompts/review-spec.md .github/workflows/factory-update.yml 2>&1)
[ -z "$touched" ] || p+="a commit of #253 edits a path the code stages may not edit: $touched"$'\n'
```

## Why it fails in CI

- `.github/workflows/ci.yml` uses `actions/checkout` with its default `fetch-depth: 1`. The clone has one commit, and
  git treats it as a root commit (its parents are grafted away).
- A path-limited `git log` lists a root commit for every path that exists in it, as if the commit added it.
  `.github/workflows/factory-update.yml` exists in the repository, so the single commit is listed for it.
- Every factory commit of this change carries `Refs: #253` in its body (for example `cea945a` "chore(factory): the
  checks of #265 fail, back to implementation", body `Refs: #253`). `--grep` matches the body, so `touched` is not
  empty and TC-019 fails, although no commit of #253 changes any of the three paths (`git log` on the full local
  history prints nothing).
- The push run of the branch checks out such a commit. The pull-request run checks out a "Merge … into …" commit with
  no `#253` in it, so whether TC-019 fails depends on the event.

No code change can make this pass. The test is locked, and `.github/workflows/ci.yml` is outside the paths the code
stages may edit.

## What the test needs

Check what the change actually edits, in a way that does not depend on the depth of the clone. For example:

- leave out root and boundary commits: run `git log` on commits that have a parent, and compare each one with its
  parent, e.g. `git log -E --grep='#253([^0-9]|$)' --format=%H` followed by
  `git diff-tree --no-commit-id --name-only -r <c>` and skipping commits without a parent; or
- skip the history check, as a pass, when the repository is shallow (`git rev-parse --is-shallow-repository` prints
  `true`), and keep the check of `follow-up.md`; or
- drop the history part and keep only the `follow-up.md` checks. The pipeline already refuses edits outside the
  allowed paths.

## A second failure seen locally, outside this change (flaky, base branch)

A full local `tests/run.sh` failed once in `tests/changelog-checks.test.sh` TC-010. In the copy with
`## 99.1.0` on top, the nested `tests/environment-base-check.test.sh` TC-024 (line 789) failed. The same check passed
in the `## 99.0.0` copy, in the outer run and when `tests/changelog-checks.test.sh` ran on its own (103 passed). Line
789 runs `cat CHANGELOG.md changelog.d/*.md 2>/dev/null | grep -qF -- "$SENTENCE"` under `set -o pipefail`. The
sentence is on line 26 of CHANGELOG.md, so `grep -q` exits early, `cat` may get SIGPIPE, and the pipeline fails
depending on timing. The fix belongs on the base branch: `grep -qF -- "$SENTENCE" CHANGELOG.md changelog.d/*.md`, with
no pipe. This change does not touch that file and cannot fix it, because test files are locked.

## Making CI fetch full history instead

The other option is a base-branch change that adds `fetch-depth: 0` to the checkout of `.github/workflows/ci.yml`.
That still leaves the test reading the true root commit as "adding" every file, so the first option is the safer one.
