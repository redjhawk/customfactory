# Issue #115 [#85 › #87] TC-026 pins the folder-rules entry to the topmost CHANGELOG section

**Problem.** `tests/static.test.sh:168` checks the *topmost* `## ` section of `CHANGELOG.md` for 'folder command rule'. That holds only while 0.10.0 is the latest release. 0.11.0 had to add an unrelated bullet (`CHANGELOG.md:8`) to keep it green.

**Suggested work.** Make TC-026 look in the `## 0.10.0` section (or anywhere in the file). Then remove the bullet 'Nothing changes for folder command rules…' from the 0.11.0 entry.

**If left as is:** Every future release has to add a folder-command-rules line to its own CHANGELOG entry, or tests/static.test.sh fails on TC-026. So each changelog after 0.10.0 carries unrelated noise.

Part of #87. From review finding R2-01 on #114 (`docs/changes/2026-12-10-0058-issue-87-85-show-the-stages-of-a-change-in-a-pro/followups.md`).

## Comments by trusted authors

