# Blocking review findings about the tests (round 1)

## R1-01 [spec] `tests/ai-requests.test.sh:1329`

FR-AIREQ-023: "`CHANGELOG.md` has an entry for the fix." TC-011 takes only the top `## ` section of CHANGELOG.md (`awk '/^## / {if (on) exit; on = 1} on'`) and greps it for 'no longer retried without its priority label'. The next release puts its own section above `## 1.2.5`, and then this test fails even though the entry is still there. FR-AIREQ-021 / #161 was opened to fix this exact problem for the 1.2.2 check ("never require ... pass unchanged when a later release sets core/VERSION above ... with a matching CHANGELOG.md section"), so this brings that regression back. Suggested fix: look for the phrase in the `## 1.2.5` section, or anywhere in CHANGELOG.md, and do not tie it to the top section, in the same way as the #161 `release_problems` check. The test file is locked, so TC-011 in testcases.md also needs changing (it says "in the top section only").

Triage: Confirmed: tests/ai-requests.test.sh:1329 greps only the top `## ` section of CHANGELOG.md, now `## 1.2.5`. The next release adds a section above it and TC-011 fails although the entry is still there. FR-AIREQ-021 (#161) removed exactly this kind of release-pinned check, so this test will break the suite on the next release.

