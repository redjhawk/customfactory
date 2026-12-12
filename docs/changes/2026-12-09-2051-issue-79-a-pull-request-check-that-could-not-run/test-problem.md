# Test problem: two checks of tests/progress-comment.test.sh (from #87) contradict this change

The implementation of this change is restored (as in 76182f2, changelog dated 2026-12-12). Every test of `tests.lock` passes, and `tests/run.sh` fails only in `tests/progress-comment.test.sh`, a test file of #87 that this change did not lock and that the developer cannot edit (test files are restored after the run):

```
  FAIL TC-020 failed checks: Round 2 · back to implement after the pull request's checks
  FAIL TC-032 the changelog's newest section mentions the progress comment
```

## TC-020: its mocked failed check has no job link

The scenario (lines 785-790) makes the mocked `gh pr checks` return `[{"name":"lint","bucket":"fail","link":""}]` once and expects the run to go back to implementation. This change's specification (and its locked TC-033 in `tests/classify-check.test.sh`, "a failed check without a job link is unreadable") says a failed check whose log cannot be read stops for the owner and never returns to `implement`. So the run now stops at merge for the owner, as specified, and no `Round 2` section appears.

Fix in the test: give the mocked failed check a job link and a readable log, so it is a real failure. In the `gh` mock (line 140), return `"link":"https://github.com/owner/repo/actions/runs/1/job/1"` for the failing answer and answer `gh api repos/*/actions/jobs/1/logs` with a non-empty log line (for example `lint: 1 error`).

## TC-032: it reads the topmost changelog section

Line 920 reads only the topmost `## ` section (`awk '/^## / {n++} n == 1'`). Every later release puts its own section on top, so this change's required `## 0.12.0` entry makes it fail. It is the same flaw #115 fixed for TC-026 and this change's tests stage fixed for #76 in `tests/static.test.sh`. The progress comment entry of #87 is in the `## 0.11.0` section.

Fix in the test: read the `## 0.11.0` section instead of the topmost one (the `changelog_section` helper of `tests/static.test.sh` does this). Writing a progress comment line into the 0.12.0 entry would make the changelog false, so the implementation leaves it.
