# Test cases for #256

All cases live in `tests/changelog-checks.test.sh` (existing helpers `fx`, `exactly`, `guard`, `expect`), which runs the real `tests/changelog-guard.sh` on fixture folders. No test code is written in this stage. Numbering continues after TC-049 of #255.

| ID | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-050 | FR-CLCHECK-018, FR-CLCHECK-016, UC-CLCHECK-007 (main flow 3, 5) | integration | Given a fixture folder with `top.test.mjs`: line 1 `import { mkdtempSync, readFileSync } from 'node:fs';`, line 2 `import { join } from 'node:path';`, line 3 `const root = process.cwd();`, line 4 `const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');`, line 5 `const top = text.split(/^## /m)[1];`. When the guard runs on the folder. Then exit 1 and the output is exactly one line, `<folder>/top.test.mjs:5: reads the topmost section ...`, with no line for 1 or 4. | An import naming `mkdtempSync` and no assignment must not exempt; the reported line is the split (5), never the import (1) or the read (4). |
| TC-051 | FR-CLCHECK-018, FR-CLCHECK-016, UC-CLCHECK-007 (main flow 4, 5) | integration | Given `top.test.mjs` as in TC-050 plus, before the read, `const dir = mkdtempSync(join(tmpdir(), 'x-'));` that the read does not use (the read still takes `join(root, 'CHANGELOG.md')`); the split sits on its own line after the read. When the guard runs. Then exit 1 and exactly one output line names `top.test.mjs:<line of the split>`, none the `mkdtempSync` or the read line. | An unrelated temporary directory in the same file does not exempt a read through another variable; `tmpdir` imported too. |
| TC-052 | FR-CLCHECK-018, UC-CLCHECK-007 (5a, 5b) | integration | Given the fixtures of TC-050 and TC-051. When the guard runs on each, twice. Then each run prints the same single line (line count 1) and exits 1, so a guard that passed a file, printed a second line or named another line would make the case fail with its message. | Repeated run identical; the `expect` message names which fixture and what the guard printed. |
| TC-053 | FR-CLCHECK-016, FR-CLCHECK-018 | integration | Given a control file equal to TC-051's but whose read uses `join(dir, 'CHANGELOG.md')`. When the guard runs. Then exit 0 and empty output. | Proves TC-051 fails because of the unused `dir`, not because of the fixture shape. |
| TC-054 | FR-CLCHECK-019, UC-CLCHECK-007 (postconditions) | integration | Given the repository tree with the new cases. When `tests/run.sh` runs (and the guard on `tests/` without argument). Then exit 0, empty guard output (the new fixtures are heredocs, built in the `fx` temporary folder, not tripping the guard). | Whole offline suite passes; guard not weakened. |
| TC-055 | FR-CLCHECK-019 | unit (whole-file search) | Given the files of the branch's commits whose message names `#256` (not the whole diff against `main`, so that the case passes on other branches and after the merge). When listed. Then every one is `tests/changelog-checks.test.sh`, a file under `docs/` or the `Step: patch` fragment `changelog.d/256.md`, the only file outside `tests/changelog-checks.test.sh` and `docs/`: `tests/changelog-guard.sh` is untouched. While `changelog.d/256.md` exists, its first line is `Step: patch`. | Tests-only change with its patch fragment; no commit naming `#256` passes. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-CLCHECK-016 | TC-050, TC-051, TC-053 |
| FR-CLCHECK-018 | TC-050 to TC-053 |
| FR-CLCHECK-019 | TC-054, TC-055 (the `Step: patch` fragment `changelog.d/256.md`) |
| UC-CLCHECK-007 | TC-050 to TC-052, TC-054 |
